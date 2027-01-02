def result($metric;$col;$others;$data):
    ($others|sort_by([(.[ $col ]|tonumber),.[1]])|first) as $best |
    ($data.cases | map({name, weight:(if $metric=="instructions" then .after else .new_ns end)}) |
        sort_by([-.weight,.name])) as $items |
    ($items|map(.weight)|add) as $total |
    ($best[$col]|tonumber) as $limit |
    ([0, $total+1-$limit]|max) as $goal |
    (first(range(0;($items|length)+1) as $k |
        select(($items[:$k]|map(.weight)|add//0)>=$goal) | $k)) as $k |
    ($total-($items[:$k]|map(.weight)|add//0)) as $fixed |
    {position:(1+([$others[]|select((.[$col]|tonumber)<$total)]|length)),peer:$best[1],
     best:$limit,total:$total,must_save:$goal,one_less_max:(if $k==0 then null else
         ($items[:($k-1)]|map(.weight)|add//0) end),selected:$items[:$k],
     fixed:$fixed,selected_max:($limit-$fixed-1)};
($table|split("\n")|.[1:-1]|map(split("\t"))) as $all |
($all|map(select(.[5:8]==["0","0","0"] and .[8]==.[9]))) as $eligible |
($eligible|map(select(.[1]!="blood-lean"))) as $peers |
$data[0] as $d |
if ($all|length)!=($all|unique_by(.[1])|length) or
   ($all|any(length!=17 or .[0]!=$key or .[16]=="" or (.[9]|tonumber)!=$d.matched)) or
   ($eligible|map(select(.[1]=="blood-lean" and .[3]=="0.0.29" and .[4]=="8" and
     (.[10]|tonumber)==$d.new_instructions and (.[11]|tonumber)==$d.new_peak_rss and (.[14]|tonumber)==$d.new_wall_ns))|length)!=1 or
   $d.labeled!=$d.correct or $d.declined!=[0,0] or $d.perf!=[$d.matched,$d.matched] or
   $d.mathlib!=false or $d.stage!="pull_request" then error("matrix") else . end |
.=={run:$d.runs[1],published_rank:false,candidates:($all|length),complete:($eligible|length),cases:$d.matched,
    labels:$d.labeled[1],instructions:result("instructions";10;$peers;$d),wall_ns:result("wall_ns";14;$peers;$d)}
