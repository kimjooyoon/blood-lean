#!/bin/sh
set -eu
sha() { shasum -a 256 "$1" | cut -d' ' -f1; }
jq -sc --arg scope "$1" --arg cpu "$(sysctl -n machdep.cpu.brand_string)" \
    --arg os "$(sw_vers -productVersion)" --arg blood "$(.tools/blood/blood --version)" \
    --arg exe "$(sha .build/locality/race)" --arg stack "$(sha bench/stream/input.sha256)" \
    '{v:1,profile:"stream",official:false,scope:$scope,cpu:$cpu,macOS:$os,blood:$blood,stack_sha256:$stack,
      binary_sha256:$exe,opt:3,workers:8,order:"ABBA",warmup:4,pairs:32,proof_cache:false,
      include_plan_time:false,runs:.}' "$2"
