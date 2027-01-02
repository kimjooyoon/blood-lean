#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
profile=${2:-relay}
case "$profile" in
    relay) base=route; artifact=18458247043; sha=3ad519bb10b22e8d2da34f4a989a26779a53045af7e488c41c1c08a84f63ad53 ;;
    bounded) base=frontier; artifact=18484297604; sha=e3f2b53496e08cd0488aca32628988637c585208660b274005392a08e97cb077 ;;
    frontier) base=congruent; artifact=18479401658; sha=d4e05641c5463e5eb03aad9b59abb651670d527e368874fa68860996437bc8b4 ;;
    congruent) base=fields; artifact=18474593805; sha=f8c8252ba67718a07bb760f4ec9b7366f250fe75cb26f59fb569e89b4ecf29ef ;;
    fields) base=compose; artifact=18470929521; sha=b4e3de402eeba0c3c3ffff564895fa6b6d3c7a50cd507465c78af29f947c3711 ;;
    compose) base=trail; artifact=18466114813; sha=dda253854df046880403c25ccafe5f80673ab7f701d0b18302ecd8231c990cbd ;;
    trail) base=witness; artifact=18464936275; sha=4c9ecef3b237c1ccdd9d7caad96a9e0174eb681e78c3e310f3f989e4dc16b627 ;;
    witness) base=pivot; artifact=18462381886; sha=d8e573a8d85c84a4f67b4d4f743e3b76a71ef060e43c6004ce52df1f9f34f7a0 ;;
    pivot) base=relay; artifact=18460801870; sha=3065c3ebf4a58dfdd4b2bc1f9528e5353cd1393b3c1cc73f1806e737c3e33438 ;;
    *) exit 2 ;;
esac
. bench/redex/pins.sh
old=$("$tool" pr-run "$first")
file=.build/round/pr-$old.json
raw=$out/results-$run.zip
tmp=$(mktemp -d "$out/job.XXXXXXXX")
trap 'rm -r "$tmp"' EXIT
verify() {
    printf '%s  %s\n' "$sha" "$1" | shasum -a 256 -c -s
}
if [[ ${1:-} == --fetch && ! -f $raw ]]; then
    gh api repos/leanprover/lean-kernel-arena/actions/artifacts/"$artifact"/zip > "$tmp/run"
    verify "$tmp/run"
    mv "$tmp/run" "$raw"
fi
verify "$raw"
"$tool" pr-peers "$first" "$file" >/dev/null
unzip -p "$raw" '_results/blood-lean_*.json' | jq -sce --arg run "$run" --slurpfile old "$file" \
    --slurpfile base "bench/$base/linux.json" -f bench/nested/job.jq > "$tmp/job"
cmp "$tmp/job" "$d/job.json"
cat "$tmp/job"
