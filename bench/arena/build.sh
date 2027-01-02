#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."

mode=${1:-native}
case "$mode" in native|pgo|rows|agent|stream|admission|redex|fold|pipe|burst|nested|apart|route|relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
profiled_checker() {
    if test "$mode" = pgo; then
        sh bench/scratch/build.sh arena bounded "$1" "$2"
        mkdir -p .build/round
        dest=$(mktemp .build/round/entry.XXXXXXXX)
        cp -p .build/bounded/arena "$dest" && mv "$dest" .build/round/arena || { rm -f "$dest"; exit 1; }
    else
        sh bench/scratch/build.sh arena "$mode" "$1" "$2"
    fi
}
case "$(uname -sm)" in
    'Darwin arm64')
        if test "$mode" = native; then exec make -s .build/blood-lean-arena; fi
        make -s bootstrap
        profiled_checker "$PWD/.tools/blood/blood" "$(xcrun --find llvm-profdata)"
        exit 0 ;;
    'Linux x86_64') ;;
    *) exit 2 ;;
esac

if test -z "${BLOOD_LEAN_NIX:-}" && command -v nix >/dev/null; then
    packages=github:NixOS/nixpkgs/ff8c1669a92f2e940794464130164ea73ed8c9a6
    BLOOD_LEAN_NIX=1 exec nix --extra-experimental-features 'nix-command flakes' shell \
        "$packages#clang" "$packages#lld" "$packages#llvm" -c sh bench/arena/build.sh "$mode"
fi
cc=$(command -v clang)
ld=$(command -v ld.lld)
major=$("$cc" -dumpversion | cut -d. -f1)
test "$major" -ge 16
"$cc" --version
"$ld" --version
"$ld" --version | grep -Eq "^LLD $major\\."
version=0.0.29
digest=9b79537d6096747979ea1d63d92a14aacd4a041ab8e1b4c6e8e74329ab421083
mkdir -p .build
stage=$(mktemp -d .build/arena-build.XXXXXXXX)
trap 'rm -rf "$stage"' EXIT
curl -fsSL --retry 3 --max-time 180 \
    "https://github.com/anomalyco/blood/releases/download/v$version/blood-$version-linux-x86_64.tar.gz" \
    -o "$stage/blood.tar.gz"
printf '%s  %s\n' "$digest" "$stage/blood.tar.gz" | sha256sum -c -
mkdir "$stage/kit"
tar -xzf "$stage/blood.tar.gz" -C "$stage/kit"
"$stage/kit/blood" --version
sh scripts/kernel.sh
cat > "$stage/clang" <<EOF
#!/bin/sh
exec "$cc" --ld-path="$ld" -Wno-unused-command-line-argument "\$@"
EOF
chmod +x "$stage/clang"
export BLOOD_CC="$PWD/$stage/clang"
if test "$mode" != native; then
    profiled_checker "$PWD/$stage/kit/blood" "$(command -v llvm-profdata)"
    exit 0
fi
"$stage/kit/blood" build blood_lean.arena.main --release --opt 3 --lto full --offline -o "$stage/blood-lean-arena"
mv "$stage/blood-lean-arena" .build/blood-lean-arena
