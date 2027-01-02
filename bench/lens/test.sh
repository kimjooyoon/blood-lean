#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/lens
tmp=$(mktemp -d .build/lens/test.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
reject() {
    local rule=$1
    shift
    if "$@" >"$tmp/out" 2>"$tmp/err"; then exit 1; fi
    grep -q "$rule" "$tmp/err"
}
for mutation in '.[0].results[0].segments[1].first+=1' '.[0].results[0].probes=0' \
    '.[1].results[2].workers=8' '.[1].results[1].fallback=1' '.[1].results[1].decls-=1'; do
    jq -c "$mutation" "$src/wtn.json" > "$tmp/work"
    reject lens_scope jq -sce --slurpfile kernel bench/route/kernel.json --slurpfile lib bench/route/mathlib.json \
        -f "$src/summary.jq" "$tmp/work" "$src/"{mathlib,timing,repeat}.json
done
for mutation in '.trials[0].visits[0].workers=10' '.trials[1].visits[1].checked-=1' \
    '.trials[0].roots|=reverse' '.trials[1].lean[1].kernel_ns[0]=0' '.trials[0].visits[1].kernel_ns|=.[1:]'; do
    jq -c "$mutation" "$src/repeat.json" > "$tmp/timing"
    reject lens_scope jq -sce --slurpfile kernel bench/route/kernel.json --slurpfile lib bench/route/mathlib.json \
        -f "$src/summary.jq" "$src/"{wtn,mathlib,timing}.json "$tmp/timing"
done
reject cli_scope jq -sce --slurpfile wtn "$src/wtn.json" --slurpfile wire "$src/wire.json" \
    -f "$src/cli.jq" "$src/cli.json" "$src/cli.json"
bin=.build/route/blood-lean
probe=.build/lens/probe
for argv in 'wtn 0' 'arena 3' 'other 8'; do
    rc=0
    "$probe" $argv .build/wtn/Chain.ndjson > "$tmp/invalid" || rc=$?
    test "$rc" = 2 && test ! -s "$tmp/invalid" || exit 1
done
for name in Missing 'Bad..name'; do
    if "$bin" replay .build/wtn/Chain.ndjson --scope "$name" > "$tmp/bad"; then exit 1; fi
    jq -e '.status!="verified" and (.code=="scope_empty" or .code=="bad_module")' "$tmp/bad" >/dev/null
done
for exe in control blood-lean; do
    printf '%s  %s\n' "$(jq -er --arg key "$exe" 'if $key=="control" then .before else .after end' "$src/cli.json")" \
        ".build/route/$exe" | shasum -a 256 -c -s
done
echo '{"corrupt":11,"invalid_cli":5,"pinned":2}'
