#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=bounded
. bench/redex/pins.sh
tmp=$(mktemp -d "$out/trim.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
prove() {
    cat "$d/Trim.lean" > "$tmp/Proof.lean"
    jq -rs -f "$d/trim.jq" "$1" "$2" >> "$tmp/Proof.lean"
    lean -DwarningAsError=true "$tmp/Proof.lean"
}
jq -sce -f "$d/local.jq" "$d"/{ci,second}.json > "$tmp/local"
"$tool" trim-local "$tmp/local" > "$tmp/mac"
prove "$tmp/local" "$tmp/mac"
jq -es '.[0].total as $a|.[1] as $r |
    all(["wall_ns","instructions"][]; . as $m|($r[$m]|[.before,.after]|map(./2|round))==
        (if $m=="wall_ns" then $a.ns else $a.instructions end))' "$d/effect.json" "$tmp/mac" >/dev/null
for change in '.[0].name=.[1].name' '.[0].old_ns=0' '.[0].before=10000000000001' '.[0].sha256="x"' '.[0:1]'; do
    jq -c "$change" "$tmp/local" > "$tmp/bad"
    if "$tool" trim-local "$tmp/bad" > "$tmp/result" 2> "$tmp/error"; then exit 1; fi
    test ! -s "$tmp/result"
    grep -q '^trim_' "$tmp/error"
done
for change in '.wall_ns.remove|=reverse' '.wall_ns.excess+=1' '.instructions.threshold+=1' '.wall_ns.removed-=1' '.matched+=1'; do
    jq -c "$change" "$tmp/mac" > "$tmp/bad"
    if jq -rs -f "$d/trim.jq" "$tmp/local" "$tmp/bad" > "$tmp/result" 2> "$tmp/error"; then exit 1; fi
    grep -q 'trim_' "$tmp/error"
done
for change in 'map(.new_ns=.old_ns|.before=.after)' 'map(.new_ns=.old_ns+1|.before=.after+1)' \
    'map(.new_ns=.old_ns+1|.before=.after+1)|.[0].new_ns-=51|.[0].before-=51'; do
    jq -c "$change" "$tmp/local" > "$tmp/synthetic"
    "$tool" trim-local "$tmp/synthetic" > "$tmp/result"
    prove "$tmp/synthetic" "$tmp/result"
done
if [[ ${1:-} == mac ]]; then cat "$tmp/mac"; exit 0; fi
"$tool" pr-trim "$first" "$second" "$d/linux.json" > "$tmp/linux"
prove "$d/linux.json" "$tmp/linux"
(cd bench/round && grep ' pr.json$' sha256 | shasum -a 256 -c -s)
span() {
    "$tool" pr-span 695 696 "$1" "$first" "$second" "$d/linux.json"
}
span bench/round/pr.json > "$tmp/span"
for change in '.cases[0].sha256=.cases[1].sha256' '.cases[0].name="different"' '.cases[0].expected="reject"'; do
    jq -c "$change" bench/round/pr.json > "$tmp/bad"
    if span "$tmp/bad" > "$tmp/result" 2> "$tmp/error"; then exit 1; fi
    test ! -s "$tmp/result"
    grep -Eq '^ci_span_(name|input)$' "$tmp/error"
done
jq -c '.cases|=reverse' bench/round/pr.json > "$tmp/reverse"
span "$tmp/reverse" | jq -c '.cases|=reverse' | cmp - "$tmp/span"
a=.build/round/pr-$("$tool" pr-run 695).json
b=.build/round/pr-$run.json
if [[ -s $a && -s $b ]]; then
    "$tool" pr 695 "$second" "$a" "$b" | cmp - "$tmp/span"
    "$tool" pr-labels 695 "$second" "$a" "$b" | cmp - "$d/labels695.json"
fi
"$tool" pr-trim 695 "$second" "$tmp/span" > "$tmp/old"
prove "$tmp/span" "$tmp/old"
jq -sce '
    . as [$mac,$linux,$span,$old,$labels,$public] |
    if $public.ours.version!=$span.baseline[:12] or $labels.runs!=$span.runs or
        $labels.correct!=$span.correct or $labels.labeled!=$span.labeled or
        $labels.different!=[] or $labels.identical!=$labels.shared or
        $labels.shared!=$labels.labeled[0] or $labels.shared!=$labels.labeled[1] or
        $labels.accepted+$labels.rejected!=$labels.shared or $span.matched!=$linux.matched
    then error("trim_labels")
    else {metric:"sum",mathlib:false,mac:$mac,linux:$linux,since695:($old+{
        versions:[$span.baseline[:12],$span.candidate[:12]],runs:$span.runs,identical:$labels.identical,
        peak_bytes:[$span.old_peak_rss,$span.new_peak_rss]})} end' \
    "$tmp"/{mac,linux,span,old} "$d"/{labels695,public}.json
