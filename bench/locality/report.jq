def nat: type=="number" and .>=0 and .<9007199254740992 and floor==.;
def hash: type=="string" and test("^[0-9a-f]{64}$");
def positive: nat and .>0;
def valid_counts:
  keys==["binders","const_types","defeq","eval","fallback","far","infer","misses","nodes","occupied","reads","whnf"] and
  all(.[]; nat) and .reads>=.misses and .misses>=.occupied and .reads>=.far;
def pass($n;$w;$p):
  .cuts as $b | ($b|length)==$w+1 and $b[0]==0 and $b[-1]==$n and
  all(range($w); . as $i| ($b[$i]|nat) and $b[$i]<$b[$i+1]) and
  (.loads|length)==$w and all(.loads[];positive) and (.loads|add)==.total.reads+$n and
  (.total|valid_counts) and (.peak_id|nat) and .peak_id<$n and (.peak|positive) and .peak<(.loads|max) and
  (.predicted|positive) and .predicted>$p.peak and .predicted<=$p.predicted and
  .predicted*$w>=$p.predicted;
def changes($n;$sign):
  length<=3 and all(.[]; (.id|nat) and .id<$n and
    all(.serial,.current,.balanced;valid_counts) and (.current.reads-.balanced.reads)*$sign>0) and
  (map(.id)|unique|length)==length and sort_by([(.balanced.reads-.current.reads)*$sign,.id])==.;
def valid_plan($pin;$s):
  .decls as $n | (.exprs|positive) and .module==$pin.module and .roots==$pin.roots and
  .export_sha256==$pin.export_sha256 and .export_sha256==$s.export_sha256 and
  $s.plan.workers==8 and $n==$s.plan.declarations and .plan.current.cuts==$s.plan.boundaries and
  (.plan | .serial as $p |
     (.digest|hash) and .row==[] and (.serial|pass($n;1;$p)) and .serial.predicted==.serial.loads[0] and
     (.current|pass($n;8;$p)) and (.balanced|pass($n;8;$p)) and .current.predicted>=.balanced.predicted and
     (.gains|changes($n;1)) and (.losses|changes($n;-1)));
def valid_run($p;$ctx;$digest):
  .module==$p.module and .export_sha256==$p.export_sha256 and .plan_sha256==$digest and
  .decls==$p.decls and .roots==$p.roots and (.interface|positive) and
  .bad_cuts==14 and .bad_proofs==2 and .schedule==$p.plan.balanced.cuts and
  all(.kernel_ns,.roots_ns,.load_ns,.identity_ns; type=="array" and length==64 and all(.[];positive)) and
  ($ctx|.module==$p.module and .result=={id:$p.plan.current.peak_id,reads:$p.plan.current.peak} and
    all(.peak,.row,.rows,.reads;positive) and .peak==((.result|tojson|utf8bytelength)+1) and
    .peak<.row and .row<.reads and .reads<.rows and
    .mcp.calls==125 and .mcp.rejected==12 and
    (.mcp|all(.setup,.peak,.values; length==2 and all(.[];positive))) and
    .mcp.peak[1]>.peak and .mcp.values[1]>.reads and .mcp.peak[1]<.mcp.values[1]);
def median: sort | (.[15]+.[16])/2;
def abba:
  . as $x | [range(64)|select(.%4==0 or .%4==3)|$x[.]] as $a |
  [range(64)|select(.%4==1 or .%4==2)|$x[.]] as $b |
  {current:($a|median),balanced:($b|median),wins:([range(32)|select($b[.]<$a[.])]|length)};
def compare($p;$ctx):
  . as $r |
  {module:.module,decls:.decls,roots:.roots,interface:.interface,
   bad_cuts:.bad_cuts,bad_proofs:.bad_proofs,
   recheck_ns:([range(64)|$r.kernel_ns[.]+$r.roots_ns[.]]|abba),
   load_ns:(.load_ns|abba),identity_ns:(.identity_ns|abba),
   reads:($p.plan|{serial:.serial.total.reads,current:.current.total.reads,balanced:.balanced.total.reads}),
   max_load:($p.plan|{current:(.current.loads|max),balanced:(.balanced.loads|max)}),
   output_bytes:($ctx|{rows,reads,peak}), peak:$ctx.result,
   wire_bytes:($ctx.mcp|{setup:(.setup|add),peak:(.peak|add),values:(.values|add)})};
def sums: . as $rs | .[0] | with_entries(.key as $k|.value=($rs|map(.[$k])|add));
def summary:
  (map(.recheck_ns)|sums) as $t | (map(.output_bytes)|sums) as $c |
  (map(.wire_bytes)|sums) as $wire |
  {official:false,profile:"stream",modules:map(.module),decls:map(.decls)|add,roots:map(.roots)|add,
   recheck_ns:($t+{pairs:(length*32),ratio:($t.current/$t.balanced),change_ppm:(1e6*($t.balanced/$t.current-1)|round)}),
   reads:(map(.reads)|sums),output_bytes:($c+{reads_to_peak:($c.reads/$c.peak)}),
   wire_bytes:($wire+{warm_ratio:($wire.values/$wire.peak),cold_ratio:(($wire.setup+$wire.values)/($wire.setup+$wire.peak))}),
   plan_time_included:false};
if length!=1 then error("samples") else .[0] end |
. as $x |
(if .scope=="all" then 5 elif .scope=="public" then 3 else error("scope") end) as $n |
if .v!=1 or .official!=false or .profile!="stream" or .workers!=8 or .order!="ABBA" or
   .warmup!=4 or .pairs!=32 or .proof_cache!=false or .include_plan_time!=false or .opt!=3 or
   (.binary_sha256|hash|not) or .stack_sha256!=$stack or
   (all(.cpu,.macOS,.blood;type=="string" and length>0)|not)
then error("protocol") else . end |
if ($pins[0]|map(.module))!=["golden","surface","step-tests","Chain","Budget"] or
   (.runs|length)!=$n or ([$plans[0],$context[0],$digests]|all(.[];length==5)|not) or
   (($key=="wtn" or $need_all) and $n!=5)
then error("coverage") else . end |
[range($n) as $i | $pins[0][$i] as $pin | $plans[0][$i] as $p | $context[0][$i] as $ctx |
  ($schedule[0].samples|map(select(.module==$pin.module))|.[0]) as $s |
  if ($p|valid_plan($pin;$s)|not) then error("plan") else . end |
  $x.runs[$i] |
  if valid_run($p;$ctx;$digests[$i]) then compare($p;$ctx) else error("record") end
] |
if $key=="total" then summary
elif $key=="all" then .
elif $key=="wtn" then .[3:]|summary
elif $key=="public" then .[:3]|summary
else map(select(.module==$key)) | if length==1 then .[0] else error("key") end end
