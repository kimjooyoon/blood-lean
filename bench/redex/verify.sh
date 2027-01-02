#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=${1:-redex}
case "$profile" in redex|fold) ;; *) exit 2 ;; esac
. bench/scratch/profile.sh
dir=bench/$profile
tmp=$(mktemp -d "$out/verify.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
(cd "$dir" && verify_hashes sha256)
verify_hashes "$dir/input.sha256"
verify_hashes bench/redex/input.sha256
verify_hashes bench/admission/input.sha256
verify_hashes bench/stream/input.sha256
verify_hashes agent/stack.sha256
"$out/audit" > "$tmp/audit"
cmp "$tmp/audit" "$dir/audit.json"
sh bench/redex/report.sh all "$profile" > "$tmp/summary"
cmp "$tmp/summary" "$dir/summary.json"
reject() {
    if "$@" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    test -s "$tmp/err"
}
reject "$out/measure" kernel pool "$dir/kernel.json" "$dir/kernel.json" total

reject "$out/measure" table "$dir/ci.json" unknown
for mutant in '.binaries[2]=("a"*64)' '.visits[0].roots+=1' '.visits[0].checked-=1' '.visits[0].retired=0'; do
    jq -c "$mutant" "$dir/repeat.json" > "$tmp/bad"
    reject "$out/measure" kernel pool "$dir/kernel.json" "$tmp/bad" total
done
data=$dir/ci.json
for mutant in '.cases[0].sha256=("")' '.cases[0].after.exit[0]=77' '.official=true' '.cases[0].before.checker="wrong"'; do
    jq -c "$mutant" "$data" > "$tmp/bad"
    reject "$out/measure" table "$tmp/bad" regressions
done
"$out/measure" table "$data" regressions > "$tmp/regressions"
jq -ce '
    def worst($k):
      def metric: .[$k]|if $k=="max_rss" then max else sort|.[1] end;
      reduce .cases[] as $r ({name:"",increase:0};
        (($r.after|metric)-($r.before|metric)) as $d |
        if $d>.increase then {name:$r.name,increase:$d} else . end);
    {ns:worst("wall_ns"),instructions:worst("instructions"),peak_rss:worst("max_rss")}' "$data" > "$tmp/want"
cmp "$tmp/want" "$tmp/regressions"
jq -e '.nodes as $g | all(.nodes.root.next[]; $g[.] != null)' "$dir/graph.json" >/dev/null
jq -se --arg profile "$profile" '.[0].nodes[$profile].entry==.[1].entry' agent/graph.json "$dir/graph.json" >/dev/null
