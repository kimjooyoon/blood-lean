#!/bin/sh
set -eu
key=$1
tmp=$2
jq -cn --slurpfile report "$tmp/plan" '
  def call($i;$tool;$args): {id:$i,method:"tools/call",params:{name:$tool,arguments:$args}};
  [
   {id:0,method:"initialize",params:{protocolVersion:"2025-11-25",capabilities:{},clientInfo:{name:"locality",version:"1"}}},
   {method:"notifications/initialized"},{id:1,method:"tools/list"},call(2;"scope";{}),
   call(3;"work";{op:"peak"}),call(4;"work";{op:"values"}),call(5;"work";{}),
   (["current","serial","balanced"][] as $p | ($report[0].plan.current.total|keys[]) as $m |
      ({pass:$p,metric:$m} as $q | $q+{op:"peak"},$q+{op:"values"},$q+{op:"at",id:($report[0].decls-1)}) |
      call(0;"work";.)),
   ({op:"at"},{op:"at",id:-1},{op:"at",id:$report[0].decls},{metric:"invalid"},{pass:"invalid"},
    {op:"unknown"},{id:0},{x:0},{op:"values",id:0},[] | call(0;"work";.)),
   call(0;"scope";{id:1}),call(0;"graph";{}),call(0;"work";{})
  ] | to_entries[] | .key as $i | .value |
  (if $i>=7 then .id=($i-1) else . end) | {jsonrpc:"2.0"}+.' > "$tmp/requests"
.build/locality/meter mcp "$key" < "$tmp/requests" > "$tmp/replies"
jq -sc --slurpfile requests "$tmp/requests" --slurpfile rows "$tmp/rows" --slurpfile plan "$tmp/plan" '
  def answer: .result.content[0].text|fromjson;
  def verify($q):
    . as $r | $q.params.arguments as $a |
    if $r.id<3 then true
    elif $q.params.name!="work" or ($a|type)!="object" then .error.code == -32602
    else ($a.op // "peak") as $op | ($a.metric // "reads") as $metric | ($a.pass // "current") as $pass |
      if ($a|has("x")) or ($op=="at")!=($a|has("id")) or ($op=="at" and ($a.id<0 or $a.id>=($rows|length))) or
         ($rows[0][$pass][$metric]==null) or (["peak","at","values"]|index($op))==null
      then .error.code == -32602
      else ($rows|map(.[$pass][$metric])) as $v | ($v|max) as $max |
        .result.isError==false and
        (answer == (if $op=="values" then $v elif $op=="at" then {id:$a.id,($metric):$v[$a.id]}
                    else {id:($v|index($max)),($metric):$max} end))
      end
    end;
  . as $r | ($requests|map(select(has("id")))) as $q | $plan[0] as $p |
  if length!=($q|length) or map(.id)!=[range(length)] or .[0].result.protocolVersion!="2025-11-25" or
    (.[1].result.tools|map(.name))!=["work","scope"] or
    (.[1].result.tools[0].inputSchema.properties.metric.enum|sort)!=($p.plan.current.total|keys) or
    (.[2]|answer)!=($p|{module,roots,decls,export_sha256,digest:.plan.digest}) or
    (all(.[];.jsonrpc=="2.0" and verify($q[.id]))|not) or (.[-1]|answer)!=(.[3]|answer)
    then error("session") else {calls:(length-2),rejected:map(select(has("error")))|length} end' \
    "$tmp/replies" > "$tmp/session"
line_bytes() { sed -n "$1p" "$2" | wc -c | tr -d ' '; }
jq -c --argjson setup_in "$(line_bytes 1,4 "$tmp/requests")" --argjson setup_out "$(line_bytes 1,3 "$tmp/replies")" \
    --argjson peak_in "$(line_bytes 5 "$tmp/requests")" --argjson peak_out "$(line_bytes 4 "$tmp/replies")" \
    --argjson values_in "$(line_bytes 6 "$tmp/requests")" --argjson values_out "$(line_bytes 5 "$tmp/replies")" \
    '.+{setup:[$setup_in,$setup_out],peak:[$peak_in,$peak_out],values:[$values_in,$values_out]}' "$tmp/session"
