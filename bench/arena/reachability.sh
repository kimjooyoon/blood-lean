#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
root=$PWD
arena=af4cbec9706232708f9f113970d0c1cf4160cef3
rev=d822b1c70b4a6ec858b54ee51f12b0cb30628982
out=$root/.build/arena-reach
sha=$(jq -er --arg rev "$arena" 'select(.revision==$rev)|.missing[]|select(.name=="reachability")|.sha256' bench/standings.json)
verify() {
    printf '%s  %s\n' "$1" "$2" | shasum -a 256 -c -s || {
        printf '{"error":"reachability_hash","file":"%s"}\n' "${2##*/}" >&2
        exit 1
    }
}
if test -f "$out/good/reachability.ndjson"; then
    verify "$sha" "$out/good/reachability.ndjson"
    test "$(cat "$out/list")" = good/reachability.ndjson
    exit 0
fi
test ! -e "$out"
test "$(lean --githash)" = 5045d0056413266e57c625dcd7c365b10e377c52
test "$(git -C .lake/packages/lean4export rev-parse HEAD)" = 076e8e57707e813375e8f9da8bf989799ace9680
kit=$root/.lake/packages/lean4export
work=$(mktemp -d "$root/.build/reach.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
fetch() (
    git init -q "$1"
    cd "$1"
    git remote add origin "$2"
    git fetch -q --depth 1 origin "$3"
    git checkout -q --detach FETCH_HEAD
    test "$(git rev-parse HEAD)" = "$3"
)
curl -fsSL --retry 3 --max-filesize 65536 \
    "https://raw.githubusercontent.com/leanprover/lean-kernel-arena/$arena/tests/reachability.yaml" -o "$work/input"
verify 3c8b2aa4b876dacab04506b73110d0a470948adbe738169bcb0277ca34216e28 "$work/input"
fetch "$work/src" https://github.com/Arrow7000/reachability "$rev"
cd "$work/src"
verify 30cb444cc38cdfdd7f8e4128136d1a9f3c38f6bf48e45059b3e8567dba4b42fa lake-manifest.json
sed -n '/^  import Bench.Graphs$/,/^  end Bench.Arena$/p' "$work/input" | sed 's/^  //' >bench/Bench/Arena.lean
verify 6e6a1b4d42dbfae9868bfdb6278701a4889ff3b6279a5ae9158b5eb05a073fef bench/Bench/Arena.lean
mkdir -p .lake/packages
jq -r '.packages[]|[.name,.url,.rev]|@tsv' lake-manifest.json >"$work/deps"
while read -r name url pin; do
    fetch ".lake/packages/$name" "$url" "$pin" </dev/null
done <"$work/deps"
export MATHLIB_NO_CACHE_ON_UPDATE=1 MATHLIB_CACHE_DIR="$work/cache"
lake exe cache get Mathlib.Data.Finset.Max Mathlib.Data.Finset.Union Mathlib.Data.Fintype.Card \
    Mathlib.Data.List.Chain Mathlib.Data.Nat.Find Mathlib.Logic.Relation >&2
lake build Bench.Arena >&2
mkdir -p "$work/data/good"
export LEAN_PATH="$kit/.lake/build/lib/lean"
lake env lean --run "$kit/Main.lean" Bench.Arena -- \
    Bench.Arena.path_reachable Bench.Arena.path_unreachable Bench.Arena.grid_reachable \
    Bench.Arena.random_reachable Bench.Arena.dag_reachable Bench.Arena.grid_shortest >"$work/data/good/reachability.ndjson"
verify "$sha" "$work/data/good/reachability.ndjson"
printf '%s\n' good/reachability.ndjson >"$work/data/list"
mv "$work/data" "$out"
