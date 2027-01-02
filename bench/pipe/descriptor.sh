#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d .build/pipe/stat.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
tool=.build/pipe/descriptor
printf 'abcdef' > "$tmp/input"
test "$("$tool" "$tmp/input")" = "file 6 6"
: > "$tmp/empty"
test "$("$tool" "$tmp/empty")" = "file 0 0"
mkfifo "$tmp/fifo"
printf 'abcdef' > "$tmp/fifo" &
writer=$!
test "$("$tool" "$tmp/fifo")" = "other 0 0"
wait "$writer"
printf 'abcdef' | (sleep 0.05; "$tool" /dev/stdin) > "$tmp/stats"
case "$(uname -s)" in
    Darwin) grep -qx 'other 6 0' "$tmp/stats" ;;
    *) grep -Eq '^other [0-9]+ 0$' "$tmp/stats" ;;
esac
cat "$tmp/stats"
