import hashlib
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time

from smoke import BIN, ROOT, call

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


def prepare(source, data, roots, tools):
    mod = source.stem
    snapshot = STORE / f"{mod}.ndjson"
    stamp = STORE / f"{mod}.json"
    env = dict(os.environ)
    env.pop("LEAN_PATH", None)
    env["BLOOD_LEAN_EXPORT"] = str(EXPORT)
    key = [digest(data), tools, roots, "pack-v1"]
    if stamp.exists() and snapshot.exists() and snapshot.stat().st_size <= 32 * 1024 * 1024:
        if stamp.read_text() == json.dumps([key, digest(snapshot.read_bytes())]):
            return snapshot, True
    with tempfile.TemporaryDirectory(dir=STORE) as tmp:
        path = Path(tmp)/source.name
        path.write_bytes(data)
        out = path.with_suffix(".ndjson")
        proc = subprocess.run([BIN, "pack", path, out, *roots], cwd=ROOT, env=env, timeout=250,
                              capture_output=True, text=True)
        if proc.returncode or json.loads(proc.stdout)["status"] != "verified":
            raise RuntimeError((proc.stdout[:512], proc.stderr[:512]))
        if out.stat().st_size > 32 * 1024 * 1024:
            raise ValueError("snapshot_limit")
        check = path.with_suffix(".json")
        check.write_text(json.dumps([key, digest(out.read_bytes())]))
        out.replace(snapshot)
        check.replace(stamp)
    return snapshot, False


def test_wtn(source, target, tools):
    data = source.read_bytes()
    names = [line.split()[1] for line in data.decode().splitlines() if line.startswith("theorem ")]
    roots = [f"{source.stem}.{name}" for name in names]
    if target not in roots or len(roots) != len(set(roots)):
        raise ValueError("root_inventory")
    snapshot, hit = prepare(source, data, roots, tools)
    start = time.perf_counter_ns()
    accepted = call("replay", snapshot, *roots)
    elapsed = time.perf_counter_ns() - start
    assert accepted["status"] == "verified" and accepted["roots"] == roots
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
        rejected = call("replay", bad, *roots, status=1)
        assert rejected["status"] == "rejected" and rejected["code"] == "TypeMismatch", rejected
    return dict(inspect=target, roots=len(roots), export_cache_hit=hit, bytes=snapshot.stat().st_size, checked=accepted["checked"],
                replay_ns=elapsed, edges=len(names), mutant=rejected["code"])


if __name__ == "__main__":
    STORE.mkdir(exist_ok=True, mode=0o700)
    tools = version_key()
    print(json.dumps([test_wtn(s, t, tools) for s, t in SETS]))
