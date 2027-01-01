import argparse
import hashlib
import json
import os
import platform
from pathlib import Path
import statistics
import sys
import subprocess
import tempfile
import time

ROOT = Path(__file__).resolve().parents[1]


def quorum(i):
    return (f"example (n a b overlap : Nat) (ha : 2 * n + {i} < 3 * a) "
            f"(hb : 2 * n < 3 * b) (hf : a + b ≤ n + overlap) : "
            f"n + {i} < 3 * overlap := by omega")


def reserve(i):
    return (f"example (left reserve charge encoded : Nat) (h : encoded ≤ charge) "
            f"(ok : charge + reserve + {i} ≤ left) : "
            f"reserve + encoded + {i} ≤ left := by omega")


def workload(n):
    return [quorum(i) if i % 2 == 0 else reserve(i) for i in range(n)]


def invoke(cmd, file, count, want=True):
    before = time.perf_counter_ns()
    p = subprocess.run([*cmd, file], capture_output=True, timeout=300)
    elapsed = time.perf_counter_ns() - before
    if p.returncode != int(not want):
        raise RuntimeError((p.returncode, p.stdout[:512], p.stderr[:512]))
    if cmd[-1] == "check":
        r = json.loads(p.stdout)
        if r["status"] != ("proved" if want else "counterexample") or r["checked"] != count:
            raise RuntimeError(r)
    elif want and p.stdout or not want and b'"severity":"error"' not in p.stdout:
        raise RuntimeError(p.stdout[:512])
    return elapsed


def sample(n, reps, cmds, file):
    lines = workload(n)
    if len(set(lines)) != n:
        raise ValueError("duplicates")
    data = ("\n".join(lines) + "\n").encode()
    file.write_bytes(data)
    ns = {k: [] for k in cmds}
    for i in range(reps):
        for key in list(cmds)[::1 if i % 2 == 0 else -1]:
            ns[key].append(invoke(cmds[key], file, n))
    med = {k: statistics.median(v) for k, v in ns.items()}
    return dict(n=n, sha256=hashlib.sha256(data).hexdigest(), ns=ns, median_ns=med,
                speedup=round(med["lean"]/med["blood"], 2))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sizes", default="1,256,2048")
    ap.add_argument("--reps", type=int, default=5)
    ap.add_argument("--min-speedup", type=float, default=0)
    a = ap.parse_args()
    os.chdir(ROOT)
    lean = Path(subprocess.check_output(["lean", "--print-prefix"], text=True).strip()) / "bin/lean"
    cmds = {"lean": [lean, "--json", "-DwarningAsError=true"],
            "blood": [ROOT / ".build/blood-lean", "check"]}
    result = dict(v=1, dataset="quorum+reserve", metric="wall_ns_per_process_including_io",
                  cache=False, machine=platform.machine(), system=platform.system(),
                  cpu_count=os.cpu_count(), lean=subprocess.check_output([lean, "-v"], text=True).strip(),
                  blood=subprocess.check_output([ROOT / ".tools/blood/blood", "--version"], text=True).strip(),
                  samples=[])
    with tempfile.TemporaryDirectory(dir=ROOT/".build") as tmp:
        file = Path(tmp)/"Batch.lean"
        for cmd in cmds.values():
            file.write_text("\n".join(workload(8))+"\n")
            invoke(cmd, file, 8)
            for bad in [quorum(2).replace("n + 2 < 3 * overlap", "n + 8 < 3 * overlap"),
                        reserve(3).replace("encoded + 3", "encoded + 4")]:
                file.write_text("\n".join(workload(4)+[bad])+"\n")
                invoke(cmd, file, 4, False)
        for n in map(int, a.sizes.split(",")):
            row = sample(n, a.reps, cmds, file)
            result["samples"].append(row)
            print(json.dumps(row), file=sys.stderr, flush=True)
    print(json.dumps(result, indent=2))
    if result["samples"][-1]["speedup"] < a.min_speedup:
        raise SystemExit(1)


if __name__ == "__main__":
    main()
