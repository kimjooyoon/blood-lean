#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
profile=$1
. bench/redex/pins.sh
if test "${2:-}" = local; then
    exec "$tool" pr-focus "$first" "$second" "$d/linux.json" "${KEY:-instructions}" "${PERCENT:-90}" "$3"
fi
if test "${2:-}" = table; then
    exec "$tool" pr-table "$first" "$second" "$d/linux.json" "${KEY:-}"
fi
case "${KEY:-root}" in
    root) jq -ce '.nodes.root' "$d"/graph.json ;;
    pipe) test "$profile" = fold; cat bench/pipe/results.json ;;
    mathlib) test "$profile" = fold; "$tool" mathlib-summary "$d/mathlib.json" ;;
    mathlib/raw) test "$profile" = fold; cat "$d/mathlib.json" ;;
    history) "$tool" pr-history "$d/linux.json" "$second" ;;
    linux/speed|linux/speed-cost) "$tool" "pr-${KEY#*/}" "$first" "$second" "$d/linux.json" ;;
    linux/impact) "$tool" pr-impact "$first" "$second" "$d/linux.json" ;;
    linux/accept|linux/reject|linux/all) "$tool" pr-group "$first" "$second" "$d/linux.json" "${KEY#*/}" ;;
    linux|linux/*) key=${KEY#linux}; "$tool" pr-table "$first" "$second" "$d/linux.json" "${key#/}" ;;
    focus/*|cost/*) mode=pr-focus; if test "${KEY%%/*}" = cost; then mode=pr-focus-cost; fi
        "$tool" "$mode" "$first" "$second" "$d/linux.json" "${KEY#*/}" "${PERCENT:-90}" ;;
    limit/peak_bytes) cat "$d/peak.json" ;;
    limit/*) jq -ce --arg metric "${KEY#limit/}" 'if $metric=="wall_ns" or $metric=="instructions" then del(.instructions,.wall_ns)+{($metric):.[$metric]} else error("metric") end' "$d"/target.json ;;
    competitors) cat "$d"/peers.tsv ;;
    peer/*) awk -F '\t' -v k="${KEY#peer/}" 'NR==1{header=$0} $2==k && NR>1{print header;print;ok=1} END{if(!ok)exit 2}' "$d"/peers.tsv ;;
    labels) cat "$d"/labels.json ;;
    cpu) cat "$d"/linux-cpu.tsv ;;
    graph/*) jq -ce --arg key "${KEY#graph/}" '.nodes[$key]' "$d"/graph.json ;;
    kernel/*) "$out"/measure kernel pool "$d"/kernel.json "$d"/repeat.json "${KEY#kernel/}" ;;
    ci/*) "$out"/measure table "$d/ci.json" "${KEY#*/}" ;;
    stream/*) jq -ce --arg key "${KEY#stream/}" '.cases[]|select(.name==$key)' "$d"/stream.json ;;
    wtn|paired|process|phases|accepted|rejected|ci|checks|context|budget|stream|all) sh bench/redex/report.sh "$KEY" "$profile" ;;
    *) exit 2 ;;
esac
