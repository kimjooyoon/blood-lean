#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
src=bench/frontier
out=.build/frontier
case ${1:-verify} in
    run)
        work=$(mktemp -d "$out/clocks.XXXXXXXX")
        trap 'rm -r "$work"' EXIT
        for m in Chain Budget; do
            input=.build/wtn/$m.ndjson
            digest=$(shasum -a 256 "$input"|cut -d' ' -f1)
            "$out/timing" workers "$input" 8 --raw > "$work/probes"
            test "$(shasum -a 256 "$input"|cut -d' ' -f1)" = "$digest"
            jq -ce --arg m "$m" --arg hash "$digest" '
                {module:$m,sha256:$hash,probes:map([.lanes[] |
                  [.decls,.declarations_ns,.compare_ns,.comparisons,.slowest_id,.slowest_ns,.slowest_compare_ns,.slowest_decl]])}
            ' "$work/probes" >> "$work/set"
        done
        jq -sce '.' "$work/set" > "$out/clocks.json"
        file=$out/clocks.json ;;
    verify) file=$src/clocks.json ;;
    *) exit 2 ;;
esac
jq -ce --slurpfile k "$src/kernel.json" '
    def mid: sort|.[length/2|floor];
    def metrics:
        . as $row |
        ($k[0].visits|map(select(.tool==3 and .module==$row.module))|first) as $ref |
        if $row.sha256!=$ref.export_sha256 or (.probes|length)!=7 or
           any(.probes[];length!=$ref.workers or (map(.[0])|add)!=$ref.checked or
                any(.[];length!=8 or .[0]<0 or .[1]<.[2] or .[2]<0 or .[3]<0 or .[4]>=$ref.checked
                    or .[5]<.[6] or .[6]<0 or .[6]>.[2] or .[5]>.[1] or (.[0]>0 and .[7]=="")))
        then error("probe_input") else
        [.probes[]|[(map(.[1])|add),(map(.[2])|add),(map(.[3])|add)]] as $work |
        {module,sha256,decls:$ref.checked,worker_ns:($work|map(.[0])|mid),compare_ns:($work|map(.[1])|mid),
         calls:($work|map(.[2])|mid),share:($work|map(.[1]/.[0])|mid),
         slowest:(.probes|map(max_by(.[5]))|sort_by(.[5])|.[3]|{id:.[4],name:.[7],ns:.[5],compare_ns:.[6]})}
        end;
    if map(.module)!=["Chain","Budget"] then error("probe_order") else
    {workers:8,probes:7,stat:"median",timer:"outer Hc.compare_new",basis:"sum of worker declaration intervals",
     instrumented:true,in_speed:false,roots:false,rows:map(metrics)} end' "$file"
