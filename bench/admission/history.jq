def nat: type=="number" and .>=0 and .<9007199254740992 and .==floor;
def check($test):
  (keys==["cold","displaced","eval","fallback","hits","infer","keys","misses","nodes","occupied","reads",
          "reread","resets","sites","writes","written"]) and
  (del(.sites)|all(.[];nat)) and
  (.reads==.hits+.misses and .misses==.cold+.displaced and .displaced<=.occupied and .occupied<=.misses and
   .keys<=.cold and .written<=.keys and .written<=.writes and .reread<=.written and
   .fallback==0 and .resets==0 and .reads>0 and .nodes>0 and .infer>0 and .eval>0) and
  (.sites|length==2 and all(.[];
     keys==["both","bypassed","eligible","type_hit","value"] and all(.[];nat) and
     .eligible>0 and .both<=.value and .both<=.type_hit and .value+.type_hit-.both<=.eligible-.bypassed and
     .bypassed==(if $test then .eligible else 0 end)));
def matches($p):
  .module==$p.module and .export_sha256==$p.export_sha256 and .roots==$p.roots and .decls==$p.decls and
  (.control|check(false)) and (.candidate|check(true)) and
  ($p.plan.current.total as $ref | .control |
    .reads==$ref.reads and .misses==$ref.misses and .occupied==$ref.occupied and .eval==$ref.eval and
    .infer==$ref.infer and .nodes==$ref.nodes and .fallback==$ref.fallback);
def sums: . as $all | .[0] | with_entries(.key as $f | .value=($all|map(.[$f])|add));
def totals:
  . as $data | (map(del(.sites))|sums) + {sites:[range(2) as $i | $data|map(.sites[$i])|sums]};
def summary:
  (map(.control)|totals) as $a | (map(.candidate)|totals) as $b |
  {modules:map(.module),decls:map(.decls)|add,roots:map(.roots)|add,
   reads:[$a.reads,$b.reads],hits:[$a.hits,$b.hits],misses:[$a.misses,$b.misses],
   cold:[$a.cold,$b.cold],displaced:[$a.displaced,$b.displaced],writes:[$a.writes,$b.writes],
   eval:[$a.eval,$b.eval],infer:[$a.infer,$b.infer],nodes:[$a.nodes,$b.nodes],
   sites:[range(2) as $i| {control:$a.sites[$i],skipped:$b.sites[$i].bypassed}]};
. as $data |
if (map(.module)!=["golden","surface","step-tests","Chain","Budget"]) or
   (all(range(5); . as $i|$data[$i]|matches($plans[0][$i]))|not) then error("history") else . end |
if $key=="wtn" then .[3:]|summary
elif $key=="public" then .[:3]|summary
elif $key=="total" then summary
else map(select(.module==$key)) | if length!=1 then error("module") else summary end end
