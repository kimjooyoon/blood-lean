#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
data=.build/arena-2027-01-01
out=.build/span
test "$("$out/reference" guards)" = 0
for engine in compact collision; do test "$("$out/$engine" guards)" = 6; done
tmp=$(mktemp -d "$out/corpus.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
test "$(cd "$data" && tr '\n' '\0' < list | xargs -0 shasum -a 256 | shasum -a 256 | cut -d' ' -f1)" = "$(jq -r .input_sha256 bench/arena/index.json)"
while IFS= read -r key; do
    case "$key" in bad/*) continue ;; good/*.ndjson) ;; *) exit 1 ;; esac
    file=$data/$key
    "$out/reference" "$file" 0 4096 >> "$tmp/reference"
    "$out/compact" "$file" 0 4096 >> "$tmp/compact"
    if [[ $(stat -f %z "$file") -le 240000 ]]; then
        "$out/collision" "$file" 0 4096 >> "$tmp/collision"
    fi
done < "$data/list"
jq -sce --slurpfile base "$tmp/reference" --slurpfile forced "$tmp/collision" --slurpfile old bench/arena/index.json '
    def projection: map([.sha256,.ids,.expressions,.bytes,.slot_bytes]);
    def small: map(select(.bytes<=240000));
    $old[0] as $ref |
    if ($base|projection)!=projection or ($forced|projection)!=(small|projection) or
       length!=$ref.accepted or (map(.expressions)|add)!=$ref.expression_ids or
       ($forced|length)!=$ref.constant_tag_inputs or ($forced|map(.expressions)|add)!=$ref.constant_tag_ids or
       any(.[]; .block!=4096 or .slot_bytes!=16 or .capacity<=.entries)
    then error("copy_ids") else
      {mode:"good",guards:12,deferred:6,block:4096,inputs:length,expressions:(map(.expressions)|add),mismatches:0,
       forced_home:0,max_bytes:240000,collisions:{inputs:($forced|length),expressions:($forced|map(.expressions)|add)},
       entries:[($base|map(.entries)|add),(map(.entries)|add)]}
    end' "$tmp/compact"
