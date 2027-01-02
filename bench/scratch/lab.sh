#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
kit=$PWD/.tools/blood/blood
profile="${2:-scratch}"
. bench/scratch/profile.sh
if test "$profile" != scratch; then test "$1" = trial; fi
mkdir -p "$out"
stage=$(mktemp -d "$out/lab.XXXXXXXX")
trap 'rm -r "$stage"' EXIT
rev=7dcca38378cc3c7acce8625c9ece306f94be1681
build() {
    "$kit" build blood_lean.lab.main --release --opt 3 --lto full --offline "$@"
}
if test "$1" = 691; then
    repo=.
    if ! git cat-file -e "$rev^{commit}" 2>/dev/null; then
        repo=$stage/base
        git init -q "$repo"
        git -C "$repo" fetch -q --depth 1 https://github.com/kimjooyoon/blood-lean.git "$rev"
        test "$(git -C "$repo" rev-parse FETCH_HEAD)" = "$rev"
    fi
    git -C "$repo" archive "$rev" src scripts package.blood package.lock workspace.blood > "$stage/old.tar"
    tar -xf "$stage/old.tar" -C "$stage"
    (cd "$stage" && sh scripts/kernel.sh && build -o lab)
else
    cp -R src vendor package.blood package.lock workspace.blood "$stage/"
    case "$1" in
        695) (cd vendor/leaner && shasum -a 256 -c -s "../../$src/kernel.sha256") ;;
        trial) apply_kernel "$stage" ;;
        *) exit 2 ;;
    esac
    gzip -dc bench/round/Golden.ndjson.gz > "$stage/golden"
    printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$stage/golden" | shasum -a 256 -c -s
    (
        cd "$stage"
        mkdir raw .build
        build --pgo generate="$PWD/raw" -o train
        if test "$profile" = burst; then
            env -i LLVM_PROFILE_FILE=raw/kernel.profraw ./train --serial arena-env golden > first
        else
            LLVM_PROFILE_FILE="$PWD/raw/kernel.profraw" ./train arena-env golden > first
        fi
        jq -e '.decision=="accept" and .checked==2330 and .deep==false' first >/dev/null
        xcrun llvm-profdata merge -o kernel.profdata raw/kernel.profraw
        build --pgo use="$PWD/kernel.profdata" -o lab > log 2>&1 || { cat log >&2; exit 1; }
        awk '/pgo: [1-9][0-9]* stale fn|top stale:|profile data may be out of date/ {bad=1} END {exit bad}' log
        ./lab arena-env golden > check
        cmp first check
    )
fi
mv "$stage/lab" "$out/lab-$1"
