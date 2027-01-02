#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
test "$(uname -sm)" = "Darwin arm64"
profile=${1:-route}
case "$profile" in route|relay|pivot|witness|trail|compose|fields|congruent|frontier|bounded) ;; *) exit 2 ;; esac
out=.build/$profile
archive=blood-lean-$profile-macos-arm64.tar.gz
tmp=$(mktemp -d "$out/dist.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
mkdir "$tmp/licenses" "$tmp/check"
cp "$out/blood-lean" "$out/arena" LICENSE "$tmp/"
cp vendor/leaner/LICENSE "$tmp/licenses/leaner"
cp .tools/blood/LICENSE "$tmp/licenses/blood"
cp .tools/blood/UNICODE-LICENSE.txt "$tmp/licenses/unicode"
cp .tools/blood/THIRD-PARTY-NOTICES.md "$tmp/licenses/notices"
"$tmp/blood-lean" graph distribution > "$tmp/manifest.json"
jq -e --arg dest "$out/$archive" --arg profile "$profile" '.output==$dest and .profile==$profile' "$tmp/manifest.json" >/dev/null
jq '."mcpServers"."blood-lean".command="./blood-lean"' .mcp.json > "$tmp/.mcp.json"
(
    cd "$tmp"
    export LC_ALL=C COPYFILE_DISABLE=1
    shasum -a 256 blood-lean arena manifest.json .mcp.json LICENSE licenses/* > sha256
    export TZ=UTC
    chmod 755 blood-lean arena
    chmod 644 manifest.json .mcp.json LICENSE licenses/* sha256
    touch -t 197001010000.00 blood-lean arena manifest.json .mcp.json LICENSE licenses/* sha256
    tar --format ustar --uid 0 --gid 0 --uname root --gname wheel -cf bundle.tar \
        blood-lean arena manifest.json .mcp.json LICENSE licenses/* sha256
    gzip -n -9 -c bundle.tar > "$archive"
    tar -xzf "$archive" -C check
    cd check
    shasum -a 256 -c -s sha256
    ./blood-lean graph "$profile-speed" | jq -e '.official==false and .mac.n==51 and .wtn.roots==24' >/dev/null
)
"$tmp/check/arena" tests/fixtures/identity.ndjson
mv "$tmp/$archive" "$out/$archive"
(cd "$out" && shasum -a 256 "$archive" > "$archive.sha256" && cat "$archive.sha256")
