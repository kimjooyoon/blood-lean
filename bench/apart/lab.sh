#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
kit=$PWD/.tools/blood/blood
profile=${1:-apart}
. bench/scratch/profile.sh
mkdir -p "$out"
stage=$(mktemp -d "$out/lab.XXXXXXXX")
trap 'rm -r "$stage"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$stage/"
apply_kernel "$stage"
gzip -dc bench/round/Golden.ndjson.gz > "$stage/golden"
printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$stage/golden" | shasum -a 256 -c -s
(
    cd "$stage"
    mkdir raw .build
    build() {
        "$kit" build blood_lean.lab.main --release --opt 3 --lto full --offline "$@"
    }
    build --pgo generate="$PWD/raw" -o train
    env -i LLVM_PROFILE_FILE=raw/kernel.profraw ./train --serial arena-env golden > first
    jq -e '.decision=="accept" and .checked==2330 and .deep==false' first >/dev/null
    xcrun llvm-profdata merge -o kernel.profdata raw/kernel.profraw
    build --pgo use="$PWD/kernel.profdata" -o lab > log 2>&1 || { cat log >&2; exit 1; }
    awk '/pgo: [1-9][0-9]* stale fn|top stale:|profile data may be out of date/ {bad=1} END {exit bad}' log
    ./lab arena-env golden > check
    cmp first check
)
mv "$stage/lab" "$out/lab-trial"
