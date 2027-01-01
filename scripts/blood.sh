#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
version=0.0.29
test "$(uname -sm)" = "Darwin arm64"
mkdir -p .tools
stage=$(mktemp -d .tools/.blood.XXXXXXXX)
trap 'rm -r "$stage"' EXIT
curl --fail --silent --show-error --location --retry 3 \
    "https://github.com/anomalyco/blood/releases/download/v$version/blood-$version-macos-arm64.tar.gz" \
    -o "$stage/blood.tar.gz"
echo "f9d08c66232ecf20ac9b57653e9556fd1f21e956e72cae2ba7cf829e303e7e86  $stage/blood.tar.gz" | shasum -a 256 -c -
mkdir "$stage/kit"
tar -xzf "$stage/blood.tar.gz" -C "$stage/kit"
"$stage/kit/blood" --version
test ! -e .tools/blood
mv "$stage/kit" .tools/blood
