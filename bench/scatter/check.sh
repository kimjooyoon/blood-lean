#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${1:-scatter}
case "$profile" in scatter|span|horner) ;; *) exit 2 ;; esac
p=bench/scatter
out=.build/$profile
tmp=$(mktemp -d "$out/test.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
"$out/lab-trial" smoke | jq -e '.smoke=="ok" and .masks==65536 and .spread_masks==65536' > /dev/null
"$out/lab-trial" memo | cmp - agent/memo.json
"$out/lab-trial" schedule all | cmp - bench/scheduling.json
"$out/lab-trial" semantics all | cmp - bench/semantics.json
gzip -dc bench/round/Golden.ndjson.gz > "$tmp/input"
printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$tmp/input" | shasum -a 256 -c -s
.lake/build/bin/kernel-ref --environment "$tmp/input" >/dev/null
"$out/arena" "$tmp/input"
"$out/arena" --serial "$tmp/input"
"$out/lab-trial" branches "$tmp/input" --serial > "$tmp/branches"
jq -e '.declarations==2330 and .eager.fallback==0 and .lazy.fallback==0 and .shadow.fallback==0 and
    .shadow.fired==.shadow.compared' "$tmp/branches" > /dev/null
bash bench/inversion/check.sh "$profile" > "$tmp/inversion"
jq -se --arg profile "$profile" '.[1].profile==$profile and (.[0]|del(.profile,.verify))==(.[1]|del(.profile,.verify))' \
    bench/inversion/report.json "$tmp/inversion" > /dev/null
bash bench/bounded/test.sh full "$profile" > "$tmp/cases"
jq -se '.[0].cases==.[1].cases and .[0].sha256==.[1].sha256 and .[1].roots==8 and (.[1].serial|length)==2' \
    bench/bounded/test.json "$tmp/cases" > /dev/null
sh bench/scratch/check.sh "$profile" > "$tmp/local"
cmp "$tmp/local" bench/bounded/local.json
jq -sce '
    . as [$l,$g,$i,$c] |
    {local:$l,golden:$g.declarations,mask_decl:$i.decls,mask_roots:$i.roots,original:$i.original,
     mutations:[($i.mutations|{accepted,rejected}),($c|{accepted,rejected})],
     cases:(1+$i.mutations.accepted+$i.mutations.rejected+($c.cases|length)),
     checks:$i.checks,official:false,scope:"fixtures"}' \
    "$tmp"/{local,branches,inversion,cases} | tee "$out/check.json" | cmp - "$p/check.json"
