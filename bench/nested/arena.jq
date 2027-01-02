def tsv: split("\n")|.[1:]|map(select(length>0)|split("\t"));
def number: if .=="" then null else tonumber end;
def precision: .*10000|round/10000;
def eligible: .[3]==0 and .[4]==0 and .[5]==0 and .[7]!=null and .[8]!=null;
def peer: [.[1],.[2],.[3],(.[5:9][]|number),(.[10]|number),(.[11]|number),(.[14]|number)];
def metric($k;$ours): {position:$k.position,leader:$k.peer,best:$k.best,ours:$ours,over_best:($ours/$k.best|precision)};
def sum_delta:
    {wall_ns:(map(.wall_ns)|add),cpu_ns:(map(.cpu_ns)|add),work_ns:(map(.work_ns)|add),
     cost_ns:(map(.cost_ns)|add),wall_minus_cpu_ns:(map(.wall_minus_cpu_ns)|add)};
. as [$run,$labels,$goal,$memory,$times] |
($times.rows|map(.delta)) as $delta |
($times.rows|map([.name,.delta.wall_ns,.delta.cpu_ns,.delta.work_ns,.delta.cost_ns])|sort_by(.[1])) as $byTime |
($times.rows|map(.cpu_ns[0])|add) as $cpu0 |
($times.rows|map(.cpu_ns[1])|add) as $cpu1 |
($cpu|tsv|.[0]) as $agg |
if $times.runs!=$run.runs or ($delta|sum_delta)!=$times.total or
   $times.total.wall_ns!=($run.new_wall_ns-$run.old_wall_ns) or
   ($agg[5:7]|map(tonumber))!=[$cpu0,$cpu1] or ($delta|length)!=$run.matched or
   any(range(0;$run.matched); . as $i |
       $run.cases[$i] as $r | $times.rows[$i] as $b | $b.delta as $t |
       $r.name!=$b.name or $r.expected!=$b.expected or $t.wall_ns!=($r.new_ns-$r.old_ns) or
       $t.cpu_ns!=($b.cpu_ns[1]-$b.cpu_ns[0]) or $t.wall_ns!=($t.cpu_ns+$t.wall_minus_cpu_ns) or
       $t.cpu_ns!=($t.work_ns+$t.cost_ns) or
       (($t.work_ns-($r.after-$r.before)*($b.cpu_ns[0]/$r.before+$b.cpu_ns[1]/$r.after)/2)|abs)>0.501)
then error("rate_scope") else . end |
($table|tsv|map(peer)|sort_by([(eligible|not),.[7]//1e18,.[0]])) as $peers |
($peers|map(select(eligible))) as $full |
($full|map(select(.[0]=="blood-lean"))|first) as $us |
($history|tsv|map([.[1],(.[4:7][]|tonumber)])) as $past |
($run.runs[1]) as $id |
($run.cases|sort_by(-.after)|.[0:4]) as $slow |
if $labels.runs!=$run.runs or $labels.identical!=$labels.shared or $labels.shared!=$run.labeled[1] or
   $goal.run!=$id or $memory.run!=$id or $goal.published_rank!=false or $memory.published_rank!=false or
   ($peers|length)!=$goal.candidates or ($peers|unique_by(.[0])|length)!=$goal.candidates or
   ($full|length)!=$goal.complete or ($full|length)!=$memory.complete or $goal.cases!=$run.matched or
   $us[2]!="0.0.29" or $us[6]!=$run.matched or $us[7:]!=[$run.new_instructions,$run.new_peak_rss,$run.new_wall_ns] or
   $past[-1]!=[$run.candidate[:12],$run.new_wall_ns,$run.new_instructions,$run.new_peak_rss]
then error("arena_scope") else
[{id:"nested-linux",body:{scope:"pull_request",published_rank:false,runs:$run.runs,
    versions:[$run.baseline[:12],$run.candidate[:12]],correct:$labels.correct,matched:$run.matched,
    accepted:$labels.accepted,rejected:$labels.rejected,wall_ns:[$run.old_wall_ns,$run.new_wall_ns],
    wall_x:($run.old_wall_ns/$run.new_wall_ns|precision),
    instructions:[$run.old_instructions,$run.new_instructions],work_x:($run.old_instructions/$run.new_instructions|precision),
    peak_bytes:[$run.old_peak_rss,$run.new_peak_rss],rss_ratio:($run.new_peak_rss/$run.old_peak_rss|precision),
    next:["nested-target","nested-history","nested-peers-1"]}},
 {id:"nested-rates",body:{runs:$run.runs,scope:"per_case_delta_sum",causal:false,cpu_ns:[$cpu0,$cpu1],
    delta:$times.total,work_ns:"round(delta_instructions*mean(cpu_ns/instructions))",
    cost_ns:"delta_cpu_ns-work_ns",columns:["test","wall_ns","cpu_ns","work_ns","cost_ns"],
    extremes:($byTime[:2]+$byTime[-2:])}},
 {id:"nested-target",body:{run:$id,published_rank:false,candidates:$goal.candidates,complete:$goal.complete,
    instructions:metric($goal.instructions;$us[7]),wall_ns:metric($goal.wall_ns;$us[9]),
    peak_bytes:metric(($memory+{best:$memory.best_bytes});$us[8]),
    largest:($slow|map([.name,.after])),largest_share:(($slow|map(.after)|add)/$us[7]|precision)}},
 {id:"nested-history",body:{scope:"pull_request",labels:$run.labeled[1],cases:$run.matched,
    columns:["rev","ns","instructions","peak_bytes"],rows:$past}}]+
 [range(0;($peers|length);7) as $i|
    {id:("nested-peers-"+($i/7+1|tostring)),body:{run:$id,published_rank:false,
        columns:["checker","language","blood","false_accept","false_reject","declines","perf_ok","instructions","peak_bytes","wall_ns"],
        rows:$peers[$i:$i+7],next:(if ($i+7)<($peers|length) then "nested-peers-"+($i/7+2|tostring) else null end)}}]
end
