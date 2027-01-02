#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/bounded
tmp=$(mktemp -d .build/bounded/public.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
tool=.build/blood-lean-standings
if [[ $# == 1 ]]; then
    "$tool" --table "$1" > "$tmp/table"
    cmp "$tmp/table" "$p/public.tsv"
    "$tool" "$1" | jq -ce '
        def entry: {rank,checker,version,blood,threads,false_accept,false_reject,declines,instructions,max_rss,virtual_s,wall_s};
        if .ours.mathlib!="accepted" or .leader.mathlib!="accepted" then error("published_mathlib") else
        {published:true,mathlib:true,source,timestamp,results_sha256,revision,checkers,instructions_per_second,
         leader:(.leader|entry),ours:(.ours|entry),table:"bench/bounded/public.tsv"}
        end' > "$tmp/report"
else
    cp "$p/public.json" "$tmp/report"
fi
jq -e --rawfile t "$p/public.tsv" '
    def rounded: .*1000|round;
    def matches($row;$rate):
        .rank==($row[0]|tonumber) and .checker==$row[1] and .version==$row[3] and .blood==$row[4] and
        [.threads,.false_accept,.false_reject,.declines]==($row[5:9]|map(tonumber)) and $row[9]=="accepted" and
        .virtual_s==(.instructions/$rate) and (.virtual_s|rounded)==($row[10]|tonumber|rounded) and
        (.wall_s|rounded)==($row[11]|tonumber|rounded) and (.max_rss/1048576|rounded)==($row[12]|tonumber|rounded);
    . as $s | ($t|split("\n")[1:-1]|map(split("\t"))) as $rows |
    .published and .mathlib and .instructions_per_second==6000000000 and .ours.checker=="blood-lean" and
    .checkers==($rows|length) and .checkers==($rows|unique_by(.[1])|length) and
    all($rows[]; length==21 and .[-1]==$s.timestamp) and
    (.leader|matches($rows[0];$s.instructions_per_second)) and
    (.ours|matches($rows[.rank-1];$s.instructions_per_second))' "$tmp/report" >/dev/null
cat "$tmp/report"
