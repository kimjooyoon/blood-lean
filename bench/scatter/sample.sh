#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=bounded
. bench/scratch/profile.sh
mkdir -p .build/scatter
d=$(mktemp -d .build/scatter/stacks.XXXXXXXX)
trap 'rm -r "$d"' EXIT
p=$d/base
mkdir -p "$p/bench/round"
cp -R src vendor package.blood package.lock workspace.blood "$p/"
apply_kernel "$p"
verify_hashes bench/witness/profile.sha256
cp bench/round/{profile.sh,Golden.ndjson.gz} "$p/bench/round/"
git apply --directory="$p" -p1 bench/witness/profile.patch
sed -i '' 's/build --pgo /build --symbols --pgo /' "$p/bench/round/profile.sh"
kit=$PWD/.tools/blood/blood
(cd "$p"; sh bench/round/profile.sh "$kit" "$(xcrun --find llvm-profdata)" arena burst) >&2
archive=.build/arena-library/good/mathlib.ndjson.zst
test "$(shasum -a 256 "$archive" | cut -d' ' -f1)" = "$(jq -r .archive bench/bounded/mathlib.json)"
mkfifo "$d/math"
zstd -qdc "$archive" > "$d/math" &
writer=$!
"$p/.build/round/arena" "$d/math" &
child=$!
sleep 0.14
sample "$child" 16 2 -file "$d/math.sample" >&2
wait "$writer"
wait "$child"
gzip -dc bench/round/Golden.ndjson.gz > "$p/golden"
printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$p/golden" | shasum -a 256 -c -s
(cd "$p"; mkdir -p raw; build() { "$kit" build blood_lean.lab.main --release --symbols --opt 3 --lto full --offline "$@"; }
 build --pgo generate="$PWD/raw" -o lab-train
 env -i LLVM_PROFILE_FILE=raw/kernel.profraw ./lab-train --serial arena-env golden > first
 jq -e '.decision=="accept" and .checked==2330 and .deep==false' first >/dev/null
 xcrun llvm-profdata merge -o lab.profdata raw/kernel.profraw
 build --pgo use="$PWD/lab.profdata" -o lab > log 2>&1 || { cat log >&2; exit 1; }
 awk '/pgo: [1-9][0-9]* stale fn|top stale:|profile data may be out of date/ {bad=1} END {exit bad}' log
 ./lab arena-env golden > check
 cmp first check) >&2
for mod in Chain Budget; do
    file=.build/wtn/$mod.ndjson
    test "$(shasum -a 256 "$file" | cut -d' ' -f1)" = "$(jq -r --arg m "$mod" '.rows[]|select(.module==$m).sha256' bench/frontier/timing.json)"
    roots=()
    while IFS= read -r root; do roots+=("$root"); done < <(jq -r '.[0][2][]' ".build/wtn/$mod.json")
    test "${#roots[@]}" = "$(if [[ $mod == Chain ]]; then echo 17; else echo 7; fi)"
    "$p/lab" profile "$file" 520 8 "${roots[@]}" > "$d/$mod.data" &
    child=$!
    sleep 0.08
    sample "$child" 14 1 -file "$d/$mod.sample" >&2
    wait "$child"
    jq -e --arg m "$mod" --slurpfile pin bench/frontier/timing.json '
      .checked==($pin[0].rows[]|select(.module==$m).decls) and
      .workers==8 and (.kernel_ns|length)==520 and .interface_decls>0' "$d/$mod.data" >/dev/null
done
bash bench/scatter/hot.sh "$d"
