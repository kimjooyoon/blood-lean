#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
tool=.build/round/compare
tmp=$(mktemp -d .build/round/focus.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
test "$("$tool" pr-focus-controls)" = ok
input=bench/round/resubmit.json
previous=696@e642869f50d8
"$tool" pr-table "$previous" 696 "$input" "" > "$tmp/table"
cmp "$tmp/table" bench/round/resubmit.tsv
a=.build/round/pr-$("$tool" pr-run "$previous").json
b=.build/round/pr-$("$tool" pr-run 696).json
if test -f "$a" && test -f "$b"; then
    "$tool" pr "$previous" 696 "$a" "$b" > "$tmp/rebuilt"
    cmp "$tmp/rebuilt" "$input"
    "$tool" pr-cpu "$previous" 696 "$a" "$b" > "$tmp/cpu"
    cmp "$tmp/cpu" bench/round/resubmit-cpu.tsv
    if "$tool" pr "$previous" 696 "$b" "$a" > "$tmp/bad" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/bad"
    grep -qx ci_run "$tmp/err"
fi
for metric in instructions wall_ns saved regressed; do
    for pct in 1 50 90 100; do
        "$tool" pr-focus "$previous" 696 "$input" "$metric" "$pct" > "$tmp/out"
        jq -e --slurpfile input_data "$input" --arg metric "$metric" --argjson pct "$pct" \
            -f bench/round/focus.jq "$tmp/out" > /dev/null
        "$tool" pr-focus-cost "$previous" 696 "$input" "$metric" "$pct" > "$tmp/sizes"
        jq -e --rawfile input_data "$input" --rawfile answer "$tmp/out" '
            .commands==1 and .raw_bytes==($input_data|utf8bytelength) and
            .reply_bytes==($answer|utf8bytelength) and .selected==($answer|fromjson|.selected|length) and
            .cases==($input_data|fromjson|.matched)' "$tmp/sizes" >/dev/null
    done
done
reject() {
    if "$tool" pr-focus "$previous" 696 "$@" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    grep -q '^ci_' "$tmp/err"
}
for x in 0 101 -1 01 ''; do reject "$input" instructions "$x"; done
reject "$input" peak_rss 90
jq -c '.cases[0].after+=1' "$input" > "$tmp/wrong"
reject "$tmp/wrong" instructions 90
