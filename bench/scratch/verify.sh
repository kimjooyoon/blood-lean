#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile="${1:-scratch}"
. bench/scratch/profile.sh
dir=$out
tmp=$(mktemp -d "$dir/control.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
bad() {
    jq -c "$2" "$src/$1.json" > "$tmp/mutant"
    rc=0
    if test "$1" = kernel; then
        "$dir/measure" kernel "$tmp/mutant" > "$tmp/out" 2> "$tmp/err" || rc=$?
    else
        "$dir/measure" table "$tmp/mutant" total > "$tmp/out" 2> "$tmp/err" || rc=$?
    fi
    test "$rc" = 1
    test ! -s "$tmp/out"
    grep -q '^scratch_' "$tmp/err"
}
jq -se '.[0].scope=="ci" and .[1].scope=="wtn" and .[0].candidate==.[1].candidate and
    .[0].candidate==.[2].binary and .[0].control==.[1].control and .[0].patch==.[1].patch and
    .[0].patch==.[3].patch and .[0].compiler==.[1].compiler and .[0].compiler==.[3].compiler and
    .[2].archive + .[2].added + .[2].extras == 505 and .[2].binders==1456 and .[2].mathlib and
    .[2].official==false and .[2].false_accept==0 and .[2].false_reject==0 and .[2].declined==0' \
    "$src/ci.json" "$src/wtn.json" "$src/local.json" "$src/kernel.json" >/dev/null
"$dir/measure" table "$src/ci.json" context > "$tmp/cost"
cmp "$tmp/cost" "$src/context.json"
awk 'NR==1{h=length($0)+1} NR>1 && NR<=52{print h+length($0)+1}' "$src/ci.tsv" | sort -n > "$tmp/bytes"
test "$(sed -n '26p' "$tmp/bytes")" = "$(jq .one_case_median_bytes "$tmp/cost")"
test "$(tail -1 "$tmp/bytes")" = "$(jq .one_case_max_bytes "$tmp/cost")"
groups="ci wtn"
if test "$profile" != scratch; then
    verify_hashes "$src/stack.sha256"
    jq -se '.[1].scope=="extras" and (.[1].cases|length)==10 and .[0].candidate==.[1].candidate and
        .[0].control==.[1].control and .[0].patch==.[1].patch and .[0].compiler==.[1].compiler' \
        "$src/ci.json" "$src/extras.json" >/dev/null
    groups="$groups extras"
fi
if test "$profile" = rows; then
    jq -se '.[0].rebuild | (.archive + .added + .accepted)==505 and .binders==1456 and .mathlib' "$src/local.json" >/dev/null
    jq -e '.training_runs==2 and (.profiles|length)==2 and .builds_from_first==2 and .identical' "$src/repeat.json" >/dev/null
fi
for group in $groups; do
    "$dir/measure" table "$src/$group.json" all > "$tmp/$group"
    cmp "$tmp/$group" "$src/$group.tsv"
    for change in '.official=true' '.scope="x"' '.patch=.source' '.candidate=.control' '.cases[0]=.cases[1]' \
        '.cases[0].before.wall_ns=[0,1,2]' '.cases[0].after.exit=[0,0,2]' '.cases[0].before.max_rss=[]' \
        '.cases[0].expected=1' '.cases[-1].after.instructions[1]=0' 'del(.cases[-1])'; do
        bad "$group" "$change"
    done
done
"$dir/measure" kernel "$src/kernel.json" > "$tmp/kernel"
cmp "$tmp/kernel" "$src/kernel.tsv"
for name in Chain Budget total; do
    "$dir/measure" kernel "$src/kernel.json" "$name" > "$tmp/$name"
done
jq -se '.[0].module=="Chain" and .[1].module=="Budget" and .[2].module=="total" and
    (.[0].trial_ns + .[1].trial_ns)==.[2].trial_ns and (.[0].pr695_ns + .[1].pr695_ns)==.[2].pr695_ns and
    .[2].pairs==16 and .[2].runs==112 and .[2].roots==24 and .[2].decls==3525 and
    all(.[]; .wins<=.pairs and .vs691==(.pr691_ns/.trial_ns) and
        .vs695==(.pr695_ns/.trial_ns) and .vsLean==(.lean_ns/.trial_ns))' \
    "$tmp/Chain" "$tmp/Budget" "$tmp/total" >/dev/null
if "$dir/measure" kernel "$src/kernel.json" invalid > "$tmp/out" 2> "$tmp/err"; then exit 1; fi
test ! -s "$tmp/out"
grep -q '^scratch_module' "$tmp/err"
for change in '.official=true' '.binaries[0]=.binaries[2]' '.revisions[1]=.revisions[0]' '.visits[1]=.visits[0]' \
    '.visits[-1].ns[0]=0' '.visits[0].roots+=1' '.visits[2].checked-=1' '.visits[3].workers+=1' \
    '.visits[0].export_sha256=.source' 'del(.visits[4])'; do
    bad kernel "$change"
done
(cd "$src" && shasum -a 256 -c -s sha256)
