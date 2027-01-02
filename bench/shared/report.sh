#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
p=bench/shared
jq -sce -f "$p/report.jq" bench/frontier/timing.json bench/retention/owned.json "${1:-$p/Chain.json}" "${2:-$p/Budget.json}"
