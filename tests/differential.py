from collections import Counter
from itertools import product
import json
import os
from pathlib import Path
import random
import subprocess
import tempfile

from smoke import ROOT, BIN, IDENTITY, call


def request(i, method, params):
    return {"jsonrpc": "2.0", "id": i, "method": method, "params": params}


def tool(i, tool_name, **args):
    return request(i, "tools/call", {"name": tool_name, "arguments": args})


def frame(obj):
    return json.dumps(obj).encode()+b"\n"


def exercise_programs():
    randomizer = random.Random(3541)
    programs = []
    for i in range(512):
        n = 1+i%3
        def row():
            return [randomizer.randint(-4, 4) for _ in range(n)]+[randomizer.randint(-7, 7)]
        bounds = [[int(j == k) for j in range(n)]+[-4] for k in range(n)]
        constraints = bounds+[row() for _ in range(i % 4)]
        programs.append(dict(name=f"p{i}", le=constraints, goal=row()))
    init = request(0, "initialize", {"protocolVersion": "2025-11-25", "capabilities": {},
                                     "clientInfo": {"name": "probe", "version": "1"}})
    ready = {"jsonrpc": "2.0", "method": "notifications/initialized"}
    with subprocess.Popen([BIN, "mcp"], stdin=subprocess.PIPE, stdout=subprocess.PIPE) as p:
        def send(blob):
            p.stdin.write(blob)
            p.stdin.flush()
            return json.loads(p.stdout.readline())
        assert send(frame(tool(-1, "graph")))["error"]["code"] == -32002
        assert send(frame(init))["id"] == 0
        p.stdin.write(frame(ready))
        assert send(b"bad\n")["error"]["code"] == -32700
        assert send(b" "*70000+b"\n")["error"]["code"] == -32600
        assert send(frame(tool(6, "plan")))["error"]["code"] == -32602
        assert send(frame(tool(7, "replay", root="foo")))["error"]["code"] == -32602
        assert send(frame(request('q"1', "ping", {})))["id"] == 'q"1'
        assert send(frame(tool(8, "check", source="", path="x")))["error"]["code"] == -32602
        counts = Counter()
        accepted = []
        for i, spec in enumerate(programs):
            response = send(frame(tool(i, "emit", **spec)))
            assert response["id"] == i
            r = json.loads(response["result"]["content"][0]["text"])
            n = len(spec["goal"])-1
            def holds(x, row):
                return sum(a*b for a,b in zip(x,row))+row[-1] <= 0
            def refutes(x):
                return all(holds(x, h) for h in spec["le"]) and not holds(x, spec["goal"])
            invalid = any(refutes(x) for x in product(range(5), repeat=n))
            counts[r["status"]] += 1
            if r["status"] == "proved":
                assert not invalid, (spec, r)
                accepted.append(r["proof"])
            elif r["status"] == "counterexample":
                xs = {v["name"]: v["value"] for v in r["witness"]}
                x = [xs[f"x{j}"] for j in range(n)]
                assert all(0 <= v <= 4 for v in x) and invalid and refutes(x), (spec, r)
            else:
                assert r["status"] == "unknown" and r["code"] in ("rows", "integer_gap")
        p.stdin.close()
        assert p.wait(timeout=5) == 0
    assert counts == {"proved": 252, "counterexample": 260}, counts
    return counts, accepted


def compare_lean(accepted):
    positive = [
        "example (x y : Nat) (h : x < y) : x + 1 ≤ y := by omega",
        "example (x : Nat) (h : 2 * x = 3) : 0 > 1 := by omega",
        "example {x : Nat} : x + x = 2 * x ∧ x ≤ x + 1 := by omega",
        "example : 2 * (3 + 1) = 8 := by decide",
    ]
    negative = [
        "example (x y : Nat) (h : x < y) : x + 2 ≤ y := by omega",
        "example (x : Nat) : x = 0 := by omega",
        "example : 1 + 1 = 3 := by decide",
        "example (x : Nat) : x ≤ x ∧ x < x := by omega",
    ]
    for line in negative:
        assert call("check", "-", data=line, status=1)["status"] == "counterexample"
    zero = call("emit", "-", data='{"name":"zero","le":[],"goal":[0,0]}')
    positive.append(zero["proof"])
    good = "\n".join(positive+accepted)+"\n"
    assert call("check", "-", data=good)["checked"] == len(positive)+len(accepted)
    p = subprocess.run(["lean", "--json", "-DwarningAsError=true", "--stdin"], input=good,
                       text=True, capture_output=True, timeout=120)
    assert p.returncode == 0, (p.stdout[:1600], p.stderr[:500])
    q = subprocess.run(["lean", "--json", "--stdin"], input="\n".join(negative)+"\n",
                       text=True, capture_output=True, timeout=60)
    errors = [json.loads(s) for s in q.stdout.splitlines()]
    assert q.returncode == 1 and {e["pos"]["line"] for e in errors if e["severity"] == "error"} == set(range(1, 5))


def boundaries():
    for line in ["", "import Std", "example : 1 = 1 := by sorry", "example (n : Nat) : n*n ≥ n := by omega",
                 "example (x x : Nat) : x = x := by omega", "example : 2=2 := by omega junk",
                 "example : 100000001 = 1 := by decide", "example : 99999999*99 = 0 := by omega",
                 "example : "+"("*26+"1"+")"*26+" = 1 := by decide", "theorem a : 0=0 := by omega\n"*2,
                 "example (x : Nat) : x=x := by decide", "example (a b c d e f g h i : Nat) : 1=1 := by omega",
                 "example : 2=2 := by omega\n#eval 1", "example : 0 = 0 := by omega\x00"]:
        assert call("check", "-", data=line, status=2)["status"] == "unknown", line
    for spec in [{"le": [],"name":"bad\n", "goal":[1]}, {"le":[[1]],"goal":[2,3],"name":"width"},
                 {"le":[],"goal":[-9223372036854775808],"name":"range"}]:
        assert call("emit", "-", data=json.dumps(spec), status=2)["status"] == "unknown"
    with tempfile.TemporaryDirectory(dir=ROOT/".build") as tmp:
        f = Path(tmp)/"Cases.lean"
        for source, stage, code in [
                ("theorem t : False := by sorry", "lean", "hasSorry"),
                ("axiom bad : False\ntheorem t : False := bad", "kernel", "UnpermittedAxiom"),
                ("def t : Nat := 7", "export", "not_local_theorem")]:
            f.write_text(source+"\n")
            r = call("verify", f, "t", status=1)
            assert r["engine"] == stage and r["code"] == code, r
        r = call("verify", IDENTITY.with_name("Identity.lean"), "Nat.add_comm", status=1)
        assert r["code"] == "not_local_theorem"
        packed = Path(tmp)/"p.ndjson"
        good = IDENTITY.with_name("Identity.lean")
        assert call("pack", good, packed, "bl_identity")["status"] == "verified"
        assert call("pack", good, packed, "bl_identity", status=2)["code"] == "create_new"
        assert call("replay", packed, "bl_identity")["status"] == "verified"
        assert call("edges", packed, "expr/9999", status=2)["error"] == "expr_id"
        assert call("edges", packed, "level/0") == {"kind": "zero"}
        cut = Path(tmp)/"cut.ndjson"
        cut.write_bytes(IDENTITY.read_bytes()[:-8])
        assert call("replay", cut, "bl_identity", status=1)["status"] == "rejected"
        assert call("replay", IDENTITY, "bl_identity", "missing", status=1)["status"] == "rejected"
    queue, visited = ["root"], set()
    while queue:
        key = queue.pop()
        if key in visited:
            continue
        visited.add(key)
        info = call("graph", key)
        assert len(json.dumps(info, ensure_ascii=False).encode()) < 768
        for edges in info.get("edges", {}).values():
            queue.extend(edges)
        queue.extend(info.get("next", []))
    assert "math" in visited


if __name__ == "__main__":
    os.chdir(ROOT)
    counts, proofs = exercise_programs()
    print(json.dumps(counts), flush=True)
    compare_lean(proofs)
    boundaries()
