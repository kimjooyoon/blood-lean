#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/span
jq -sce --arg patch "$(shasum -a 256 "$p/input.sha256" | cut -d' ' -f1)" -f "$p/summary.jq" \
    "$p"/{kernel,repeat,total,pairs,mathlib,mathlib2,mathlib3,library,quick,extended,corpus,proof}.json \
    bench/scatter/check.json bench/frontier/timing.json
