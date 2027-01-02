#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
tmp=$(mktemp -d .build/round/ci.XXXXXXXX)
trap 'rm -r "$tmp"' EXIT
tool=.build/round/compare
pr_file() {
    run=$("$tool" pr-run "$1") || return 1
    file=.build/round/pr-$run.json
    if ! test -f "$file"; then
        gh run download "$run" --repo leanprover/lean-kernel-arena --name site-results --dir "$tmp/$run" || return 1
        "$tool" pr-peers "$1" "$tmp/$run/results.json" >/dev/null || return 1
        mv "$tmp/$run/results.json" "$file" || return 1
    fi
    printf '%s\n' "$file"
}
case "${1:-round-ci}" in
    round-ci) old=691; new=695 ;;
    round-pr|round-pr-cpu) old=${FROM_PR:-695}; new=${PR:-696} ;;
    round-pr-peers)
        new=${PR:-696}
        file=$(pr_file "$new")
        "$tool" pr-peers "$new" "$file"
        exit 0 ;;
    *) exit 2 ;;
esac
left=$(pr_file "$old")
right=$(pr_file "$new")
mode=pr
if test "${1:-}" = round-pr-cpu; then mode=pr-cpu; fi
"$tool" "$mode" "$old" "$new" "$left" "$right"
