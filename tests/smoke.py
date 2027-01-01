import json
from pathlib import Path
import subprocess
import tempfile

ROOT = Path(__file__).resolve().parents[1]
BIN = ROOT / ".build/blood-lean"
IDENTITY = ROOT / "tests/fixtures/identity.ndjson"


def call(*args, data="", status=0):
    p = subprocess.run([BIN, *args], input=data, capture_output=True, text=True, timeout=130, cwd=ROOT)
    if p.returncode != status:
        raise AssertionError((args, p.returncode, p.stdout[:600], p.stderr[:600]))
    return json.loads(p.stdout)


def main():
    goal = "example (n : Nat) (h : 2 * n < 7) : n ≤ 3"
    suffix = call("plan", "-", data=goal)["proof"]
    assert call("check", "-", data=goal + suffix)["status"] == "proved"
    bad = call("plan", "-", data=goal[:-1]+"2", status=1)
    assert bad["witness"] == [{"name": "n", "value": 3}]
    assert call("check", "-", data=goal+" := by sorry", status=2)["status"] == "unknown"
    assert call("replay", IDENTITY, "bl_identity")["checked"] == 1
    assert call("replay", IDENTITY, "bl_missing", status=1)["code"] == "missing_theorem"
    decl = call("edges", IDENTITY, "bl_identity")
    assert call("edges", IDENTITY, decl["type_expr"])["kind"] == "forall"
    assert call("edges", IDENTITY, decl["value_expr"])["kind"] == "lam"
    with tempfile.TemporaryDirectory() as tmp:
        file = Path(tmp) / "invalid.ndjson"
        file.write_text(IDENTITY.read_text().replace('"value":6', '"value":0'))
        assert call("replay", file, "bl_identity", status=1)["status"] == "rejected"
    messages = [
        dict(method="initialize", id=0, params={"protocolVersion": "2025-11-25", "capabilities": {},
                                               "clientInfo": {"name": "test", "version": "1"}}),
        dict(method="notifications/initialized"),
        dict(method="tools/list", id=1),
        dict(method="tools/call", id="root", params={"name": "graph", "arguments": {}}),
        dict(method="tools/call", id=2, params={"name": "replay", "arguments": {"root": "bl_identity"}}),
    ]
    frames = "".join(json.dumps(dict(jsonrpc="2.0", **m))+"\n" for m in messages)
    out = subprocess.run([BIN, "mcp", IDENTITY], input=frames, capture_output=True, text=True,
                         check=True, timeout=10)
    rows = [json.loads(frame) for frame in out.stdout.splitlines()]
    assert [m["id"] for m in rows] == [0, 1, "root", 2]
    assert {t["name"] for t in rows[1]["result"]["tools"]} == {"graph", "check", "plan", "emit", "replay"}
    assert json.loads(rows[2]["result"]["content"][0]["text"]) == call("graph")
    assert json.loads(rows[3]["result"]["content"][0]["text"])["status"] == "verified"
    print(json.dumps({"smoke": "ok"}))


if __name__ == "__main__":
    main()
