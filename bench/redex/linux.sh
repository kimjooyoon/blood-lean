#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=redex
case "${1:-}" in
    redex|fold|burst|nested|apart|route|relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) profile=$1; shift ;;
    ""|--fetch) ;;
    *) exit 2 ;;
esac
case "${1:-}" in ""|--fetch) ;; *) exit 2 ;; esac
test "$#" -le 1
. bench/redex/pins.sh
tmp=$(mktemp -d .build/round/check.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
test "$("$tool" pr-run "$second")" = "$run"
if test "${1:-}" = --fetch; then
    FROM_PR=$first PR=$second sh bench/round/ci.sh round-pr > "$tmp/live"
    cmp "$tmp/live" "$d/linux.json"
fi
"$tool" pr-table "$first" "$second" "$d/linux.json" "" > "$tmp/paired"
cmp "$tmp/paired" "$d/linux.tsv"
"$tool" pr-history "$d/linux.json" "$second" > "$tmp/history"
cmp "$tmp/history" "$d/history.tsv"
certify() {
    jq -e --arg key "$second" --rawfile table "$d/peers.tsv" --slurpfile data "$d/linux.json" \
        -f bench/redex/target.jq "$1" >/dev/null
}
certify "$d/target.json"
"$tool" pr-impact "$first" "$second" "$d/linux.json" > "$tmp/impact"
verify_peak() {
    jq -es --rawfile table "$d/peers.tsv" -f bench/round/peak.jq "$1" "$2" "$d/linux.json" >/dev/null
}
verify_peak "$d/peak.json" "$tmp/impact"
"$tool" pr-speed "$first" "$second" "$d/linux.json" > "$tmp/speed"
"$tool" pr-speed-cost "$first" "$second" "$d/linux.json" > "$tmp/sizes"
jq -e --slurpfile summary "$d/linux.json" --rawfile source "$d/linux.json" --rawfile impact "$tmp/impact" \
    --rawfile table "$tmp/paired" --rawfile speed "$tmp/speed" '
    $summary[0] as $d | ($impact|fromjson|.instructions) as $x | ($speed|fromjson) as $s |
    .calls_before==2 and .calls_after==1 and .source_bytes==($source|utf8bytelength) and
    .table_bytes==($table|utf8bytelength) and .impact_bytes==($impact|utf8bytelength) and
    .reply_bytes==($speed|utf8bytelength) and .prior_over_reply==((.table_bytes+.impact_bytes)/.reply_bytes) and
    $s.baseline==$d.baseline[:12] and $s.candidate==$d.candidate[:12] and
    $s.correct==$d.labeled[1] and $s.matched==$d.matched and
    $s.wall_x==($d.old_wall_ns/$d.new_wall_ns) and $s.work_x==($d.old_instructions/$d.new_instructions) and
    $s.peak_after_over_before==($d.new_peak_rss/$d.old_peak_rss) and $s.largest_work_change==$x.name and
    $s.work_saved==($x.before-$x.after) and $s.other_work_x==($x.other_before/$x.other_after) and
    (($s.rate_x-(($d.new_instructions/$d.new_wall_ns)/($d.old_instructions/$d.old_wall_ns)))|abs)<1e-12' "$tmp/sizes" >/dev/null
jq -c '.cases[0].sha256=("a"*64)' "$d/linux.json" > "$tmp/bad"
if "$tool" pr-speed "$first" "$second" "$tmp/bad" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
test ! -s "$tmp/out"
grep -qx ci_record "$tmp/err"
for mutation in '.cap_bytes+=1' '.position+=1' '.selected+=[{name:"extra",weight:1}]'; do
    jq -c "$mutation" "$d/peak.json" > "$tmp/bad"
    if verify_peak "$tmp/bad" "$tmp/impact"; then exit 1; fi
done
jq -c '.wall_ns.other_before+=1' "$tmp/impact" > "$tmp/bad"
if verify_peak "$d/peak.json" "$tmp/bad"; then exit 1; fi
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
    "$tool" pr-peak "$second" "$new" > "$tmp/peak"
    cmp "$tmp/peak" "$d/peak.json"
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
