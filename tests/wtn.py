import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time

from smoke import ROOT, call

STORE = ROOT / ".build/wtn"
EXPORT = ROOT / ".lake/build/bin/blood-lean-export"
SETS = [
    (Path(os.environ.get("WTN", ROOT.parent/"wtn"))/"spec/lean/Chain.lean", "Chain.safe"),
    (Path(os.environ.get("WTN_ZYME", ROOT.parent/"wtn-zyme"))/"proof/Budget.lean", "Budget.cumulative"),
]


def digest(data):
    return hashlib.sha256(data).hexdigest()


def version_key():
    h = hashlib.sha256()
    with EXPORT.open("rb") as f:
        for part in iter(lambda: f.read(1 << 20), b""):
            h.update(part)
    h.update(subprocess.check_output(["lean", "--version"], cwd=ROOT))
    return h.hexdigest()


def prepare(source, target, tools):
    data = source.read_bytes()
    mod = source.stem
    snapshot = STORE / f"{mod}.ndjson"
    stamp = STORE / f"{mod}.json"
    env = dict(os.environ)
    env.pop("LEAN_PATH", None)
    key = [digest(data), tools, target, "warningAsError=true"]
    if stamp.exists() and snapshot.exists():
        if stamp.read_text() == json.dumps([key, digest(snapshot.read_bytes())]):
            return snapshot, True
    with tempfile.TemporaryDirectory(dir=STORE) as tmp:
        path = Path(tmp)/source.name
        path.write_bytes(data)
        subprocess.run(["lean", "-DwarningAsError=true", "-R", tmp, "-o", path.with_suffix(".olean"), path],
                       check=True, cwd=ROOT, env=env, timeout=120)
        out = path.with_suffix(".ndjson")
        with out.open("wb") as f:
            subprocess.run([EXPORT, mod, target], cwd=ROOT, env=dict(env, LEAN_PATH=tmp),
                           stdout=f, check=True, timeout=120)
        if out.stat().st_size > 32 * 1024 * 1024:
            raise ValueError("snapshot_limit")
        check = path.with_suffix(".json")
        check.write_text(json.dumps([key, digest(out.read_bytes())]))
        out.replace(snapshot)
        check.replace(stamp)
    return snapshot, False


def test_wtn(source, target, tools):
    snapshot, hit = prepare(source, target, tools)
    start = time.perf_counter_ns()
    accepted = call("replay", snapshot, target)
    elapsed = time.perf_counter_ns() - start
    assert accepted["status"] == "verified" and accepted["roots"] == [target]
    names, start = [], 0
    while start is not None:
        page = call("edges", snapshot, target, str(start))
        names.extend(page["edges"])
        start = page["next"]
    assert len(names) == len(set(names)) == page["total"]
    with tempfile.TemporaryDirectory(dir=STORE) as tmp:
        bad = Path(tmp)/"mutant.ndjson"
        data, last = snapshot.read_bytes().rstrip().rsplit(b"\n", 1)
        row = json.loads(last)
        row["thm"]["value"] = row["thm"]["type"]
        bad.write_bytes(data+b"\n"+json.dumps(row, separators=(",", ":")).encode()+b"\n")
        rejected = call("replay", bad, target, status=1)
        assert rejected["status"] == "rejected" and target in rejected["detail"], rejected
    return dict(root=target, export_cache_hit=hit, bytes=snapshot.stat().st_size, checked=accepted["checked"],
                replay_ns=elapsed, edges=len(names), mutant=rejected["code"])


if __name__ == "__main__":
    STORE.mkdir(exist_ok=True, mode=0o700)
    tools = version_key()
    print(json.dumps([test_wtn(s, t, tools) for s, t in SETS]))
