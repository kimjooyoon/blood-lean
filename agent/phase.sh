#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
profile=agent
if test "$1" = phase-stream; then profile=stream; fi
. bench/scratch/profile.sh
kit=$PWD/.tools/blood/blood
mkdir -p "$out"
tmp=$(mktemp -d "$out/phase.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
cp -R src vendor package.blood package.lock workspace.blood "$tmp/"
case "$1" in
    phase-695) (cd vendor/leaner && verify_hashes ../../agent/kernel.sha256) ;;
    phase-agent|phase-stream) apply_kernel "$tmp" ;;
    *) exit 2 ;;
esac
cp bench/arena/phases.blood bench/arena/trace.blood bench/arena/layout.blood "$tmp/src/"
gzip -dc bench/round/Golden.ndjson.gz > "$tmp/gold"
printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$tmp/gold" | shasum -a 256 -c -s
(
    cd "$tmp"
    build() {
        "$kit" build blood_lean.phases.main --release --opt 3 --lto full --offline "$@"
    }
    mkdir raw
    build --pgo generate="$PWD/raw" -o train
    LLVM_PROFILE_FILE="$PWD/raw/train.profraw" ./train --pass check gold > out
    jq -e '.checked==2330 and .declarations==2330' out >/dev/null
    xcrun llvm-profdata merge -o profile raw/train.profraw
    build --pgo use="$PWD/profile" -o bin >log 2>&1 || { cat log >&2; exit 1; }
    awk '/pgo: [1-9][0-9]* stale fn|top stale:|profile data may be out of date/ {bad=1} END {exit bad}' log
    ./bin --pass check gold | jq -e '.checked==2330 and .declarations==2330' >/dev/null
)
mv "$tmp/bin" "$out/$1"
