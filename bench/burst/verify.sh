#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d .build/burst/verify.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
tool=.build/round/compare
reject() {
    if "$tool" burst-summary "$1" "$2" > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
    grep -q '^mathlib_' "$tmp/err"
}
for feed in fifo stdin; do
    file=bench/burst/$feed-2.json
    for mutate in '.official=true' '.sha256=("a"*64)' '.before.exit[1]=1' '.after.instructions[0]=0' \
        '.order|=sort' '.baseline=.candidate' '.before.max_rss=[]' '.after.wall_ns[0]=0' \
        '.peak_footprint=null' '.peak_footprint[1]=0' '.peak_footprint|=.[0:3]'; do
        jq -c "$mutate" "$file" > "$tmp/invalid"
        reject "$feed" "$tmp/invalid"
    done
done
reject stdin bench/burst/fifo.json
reject fifo bench/burst/stdin.json
reject fifo bench/fold/mathlib.json
reject fold bench/fold/mathlib.json
bash bench/burst/pages.sh json > "$tmp/rows"
jq -e --slurpfile raw bench/burst/fifo.json --slurpfile again bench/burst/stdin.json '
    def metadata: del(.before,.after,.order,.peak_footprint);
    ($raw[0]|metadata)==($again[0]|metadata) and
    (map(.id)==["burst","burst-fifo","burst-stdin","burst-wtn","burst-scope","burst-checks","burst-cost","burst-method","burst-speed","burst-phases","burst-local","burst-transport","burst-linux","burst-peers","burst-history","burst-budget","burst-stack"]) and
    all(.body | (tojson|utf8bytelength)<=1024) and
    (.[3].body|.decls==3525 and .roots==24 and .runs==224 and .goal_x==10000 and
        .meets_target==(.burst_ns<=.max_ns) and .max_ns==(.lean_ns/.goal_x|floor)) and
    (.[4].body|.bytes==(.feed_count-1)*1048576+.final_bytes and .final_bytes>0 and .final_bytes<=1048576) and
    (.[5].body|.universal_equivalence=="unproved" and .archive==493 and .added==2 and .binders==1456) and
    (.[6].body.query==.[8].id and .[6].body.cli_bytes==(.[8].body|tojson|utf8bytelength+1) and
        .[6].body.wtn.cli_bytes==(.[3].body|tojson|utf8bytelength+1)) and
    (.[8].body=={official:false,wtn:(.[3].body|{vs_lean,vs_fold}),
        mathlib_vs_pipe:{fifo:.[1].body.elapsed_x,stdin:.[2].body.elapsed_x}}) and
    (.[12].body as $linux | .[14].body.rows[-2:] as $rows |
        ($rows|map(.[0]))==$linux.runs and ($rows|map(.[1]))==$linux.revs and
        ($rows|map(.[3]))==$linux.wall_ns and ($rows|map(.[4]))==$linux.instructions and
        ($rows|map(.[5]))==$linux.max_rss_bytes) and
    (.[15].body | .min_changed==(.selected|length) and .max_saved_one_fewer<.must_save and
        .others_unchanged+(.selected|map(.weight)|add)==.total and
        .others_unchanged+.max_for_selected+1==.best)
' "$tmp/rows" >/dev/null
for m in '.visits[2].checked=0' '.visits[1].roots=0' '.visits[3].ns[0]=0'; do
    jq -c "$m" bench/burst/kernel.json > "$tmp/bad"
    if .build/burst/measure kernel pool "$tmp/bad" bench/burst/repeat.json total > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
    test ! -s "$tmp/out"
done
