#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
target=${2:-relay}
case "$target" in
    relay) parent=route ;;
    pivot) parent=relay ;;
    witness) parent=pivot ;;
    trail) parent=witness ;;
    compose) parent=trail ;;
    fields) parent=compose ;;
    *) exit 2 ;;
esac
src=bench/$target
bin=.build/$target
mkdir -p "$bin"
tmp=$(mktemp -d "$bin/weights.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
build() (
    profile=$1
    . bench/scratch/profile.sh
    p=bench/relay
    stage=$tmp/$1
    mkdir "$stage"
    cp -R src vendor package.blood package.lock workspace.blood "$stage/"
    apply_kernel "$stage"
    git apply --directory="$stage" -p1 "$p/weights.patch"
    cp "$p/weights.blood" "$stage/vendor/leaner/src/"
    cp "$p/weigh.blood" "$p/weigh_main.blood" "$stage/src/"
    kit=$PWD/.tools/blood/blood
    (cd "$stage"; "$kit" build blood_lean.weights.main --release --opt 2 --offline -o weights) >&2
    mv "$stage/weights" "$bin/$2"
)
case "${1:-}" in
    --build) build "$parent" "weights-$parent"; build "$target" weights; exit 0 ;;
    "") ;;
    *) exit 2 ;;
esac
for key in Chain Budget;do
    file=.build/wtn/$key.ndjson
    digest=$(shasum -a 256 "$file"|cut -d' ' -f1)
    for tool in "weights-$parent" weights;do
        "$bin/$tool" "$file" > "$tmp/$tool"
        "$bin/$tool" "$file" | cmp - "$tmp/$tool"
    done
    test "$(shasum -a 256 "$file"|cut -d' ' -f1)" = "$digest"
    jq -sce --arg module "$key" --arg digest "$digest" --slurpfile old "bench/$parent/audit.json" --slurpfile new "$src/audit.json" '
        def valid($audit):
            .declarations as $n |
            ($audit[0].cases|map(select(.name==$module and .sha256==$digest))) as $m |
            ($m|length)==1 and .declarations==$m[0].declarations and .nodes==$m[0].lazy.nodes and
            .fallback==0 and .retries==0 and .ticks>0 and
            (.top|length)==8 and (.top|map(.id)|unique|length)==8 and
            .top==(.top|sort_by(-.ticks,.id)) and (.top|map(.ticks)|add)<=.ticks and
            all(.top[]; .ticks>0 and .id>=0 and .id<$n and (.decl|length)>0);
        if (.[0]|valid($old)) and (.[1]|valid($new))
        then {module:$module,sha256:$digest,before:.[0],after:.[1]} else error("weights") end' \
        "$tmp/weights-$parent" "$tmp/weights" >> "$tmp/rows"
done
jq -sce --arg a "$parent" --arg b "$target" '{unit:"Hc.step_on calls",scope:"in-order declarations",timing:false,order:[$a,$b],repeats:2,inputs:.}' "$tmp/rows"
