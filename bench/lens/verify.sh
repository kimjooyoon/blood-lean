#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
shasum -a 256 -c -s bench/lens/agent.sha256
shasum -a 256 -c -s bench/lens/input.sha256
jq -sce --slurpfile kernel bench/route/kernel.json --slurpfile lib bench/route/mathlib.json -f bench/lens/summary.jq bench/lens/{wtn,mathlib,timing,repeat}.json | cmp - bench/lens/summary.json
jq -sce --slurpfile wtn bench/lens/wtn.json --slurpfile wire bench/lens/wire.json -f bench/lens/cli.jq bench/lens/{cli,cli-repeat}.json | cmp - bench/lens/cli-summary.json
jq -e '
    [.inputs[].name]==["Chain","Budget"] and .identical_roots==true and .handshake==false and .discovery==false and
    .metric=="utf8" and all(.inputs[];.controls==18 and .root.calls>0 and .roots.calls==1 and .module.calls==1) and
    (. as $w | all(["root","roots","module"][]; . as $selector |
        all(["calls","request","reply"][]; . as $key |
           ($w.inputs|map(.[$selector][$key])|add)==$w[$selector][$key] and $w[$selector][$key]>0)))
' bench/lens/wire.json >/dev/null
