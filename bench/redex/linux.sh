#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
tool=.build/round/compare
d=bench/redex
tmp=$(mktemp -d .build/round/check.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
first=696
second=696@cde720ff0cf2
test "$("$tool" pr-run "$second")" = 53247125650
if test "${1:-}" = --fetch; then
    FROM_PR=$first PR=$second sh bench/round/ci.sh round-pr > "$tmp/live"
    cmp "$tmp/live" "$d/linux.json"
fi
"$tool" pr-table "$first" "$second" "$d/linux.json" "" > "$tmp/paired"
cmp "$tmp/paired" "$d/linux.tsv"
"$tool" pr-history "$d/linux.json" > "$tmp/history"
cmp "$tmp/history" "$d/history.tsv"
certify() {
    jq -e --arg key "$second" --rawfile table "$d/peers.tsv" --slurpfile data "$d/linux.json" \
        -f "$d/target.jq" "$1" >/dev/null
}
certify "$d/target.json"
jq -es '.[0] as $r | .[1] as $m |
    $r.runs==$m.runs and $r.labeled==$m.labeled and $r.correct==$m.correct and
    $r.labeled==[$r.shared,$r.shared] and $r.shared==($r.accepted+$r.rejected) and
    $r.identical==$r.shared and $r.different==[]' "$d/labels.json" "$d/linux.json" >/dev/null
for mutation in '.instructions.one_less_max+=1' '.wall_ns.peer="missing"' '.cases+=1' '.published_rank=true'; do
    jq -c "$mutation" "$d/target.json" > "$tmp/bad"
    if certify "$tmp/bad"; then exit 1; fi
done
old=.build/round/pr-$("$tool" pr-run "$first").json
new=.build/round/pr-$("$tool" pr-run "$second").json
if test -f "$old" && test -f "$new"; then
    "$tool" pr "$first" "$second" "$old" "$new" > "$tmp/paired"
    cmp "$tmp/paired" "$d/linux.json"
    "$tool" pr-labels "$first" "$second" "$old" "$new" > "$tmp/labels"
    cmp "$tmp/labels" "$d/labels.json"
    "$tool" pr-cpu "$first" "$second" "$old" "$new" > "$tmp/cpu"
    cmp "$tmp/cpu" "$d/linux-cpu.tsv"
    "$tool" pr-peers "$second" "$new" > "$tmp/peers"
    cmp "$tmp/peers" "$d/peers.tsv"
    "$tool" pr-target "$second" "$new" > "$tmp/target"
    cmp "$tmp/target" "$d/target.json"
    if "$tool" pr-target "$second" "$old" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    grep -qx ci_run "$tmp/err"
    if test -f .build/arena-2027-01-01/list; then
        (cd .build/arena-2027-01-01 && xargs shasum -a 256 < list) > "$tmp/hashes"
        jq -Ren '[inputs|split("  ")|{name:(.[1]|sub("^[^/]+/";"")|sub("[.]ndjson$";"")),
            outcome:(if .[1]|startswith("bad/") then "reject" else "accept" end),sha256:.[0]}]' \
            < "$tmp/hashes" > "$tmp/archive"
        jq -es '. as [$archive,$replay,$stream,$raw] |
            ($archive+($replay.added|map({name:.file,outcome:.expected,sha256}))+
                ($stream.cases|map({name,outcome:"accept",sha256}))) as $local |
            ($raw.tests|map(select(.outcome!="either")|{name,outcome,sha256})) as $pr |
            ($local|length)==505 and ($local|unique_by(.name)|length)==505 and
            ($pr|length)==496 and ($pr-$local)==[]' \
            "$tmp/archive" bench/arena/replay-merged.json "$d/stream.json" "$new" >/dev/null
    fi
fi
for key in accept reject all; do
    "$tool" pr-group "$first" "$second" "$d/linux.json" "$key" > "$tmp/group"
    jq -e --slurpfile source "$d/linux.json" --arg key "$key" '
        ($source[0].cases | map(select($key=="all" or .expected==$key))) as $rows |
        .=={outcome:$key,cases:($rows|length),instructions:[($rows|map(.before)|add),($rows|map(.after)|add)],
            wall_ns:[($rows|map(.old_ns)|add),($rows|map(.new_ns)|add)],
            peak_bytes:[($rows|map(.old_rss)|max),($rows|map(.new_rss)|max)],
            wall_wins:($rows|map(select(.new_ns<.old_ns))|length),
            rss_wins:($rows|map(select(.new_rss<.old_rss))|length),
            instruction_wins:($rows|map(select(.after<.before))|length)}' "$tmp/group" >/dev/null
done
for metric in instructions wall_ns saved regressed; do
    "$tool" pr-focus "$first" "$second" "$d/linux.json" "$metric" 90 > "$tmp/picks"
    jq -e --slurpfile input_data "$d/linux.json" --arg metric "$metric" --argjson pct 90 \
        -f bench/round/focus.jq "$tmp/picks" >/dev/null
done
