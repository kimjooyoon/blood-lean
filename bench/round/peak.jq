def impact($a;$b):
  [.cases[]|{name,before:.[$a],after:.[$b]}] as $xs |
  ($xs|map((.before-.after)|abs)|max) as $top |
  first($xs[]|select(((.before-.after)|abs)==$top)) as $case |
  $case + {other_before:(($xs|map(.before)|add)-$case.before),
           other_after:(($xs|map(.after)|add)-$case.after),
           improved:($xs|map(select(.before>.after))|length),
           regressed:($xs|map(select(.before<.after))|length)};
. as [$peak,$impact,$d] |
($table|split("\n")|.[1:-1]|map(split("\t"))) as $all |
($all|map(select(.[5:8]==["0","0","0"] and .[8]==.[9]))) as $eligible |
($eligible | map(select(.[1]!="blood-lean")) | sort_by([(.[11]|tonumber),.[1]]) | first) as $other |
($other[11]|tonumber) as $best |
($d.cases|map(.new_rss)|max) as $rss |
($d.cases|map(select(.new_rss>=$best)|{name,weight:.new_rss}) | sort_by([-.weight,.name])) as $must |
$best>0 and $rss==$d.new_peak_rss and
$peak=={run:$d.runs[1],published_rank:false,cases:$d.matched,candidates:($all|length),
        complete:($eligible|length),position:(1+([$eligible[]|select((.[11]|tonumber)<$rss)]|length)),
        peak_bytes:$rss,peer:$other[1],best_bytes:$best,cap_bytes:($best-1),selected:$must} and
$impact==($d|{cases:.matched,wall_ns:impact("old_ns";"new_ns"),instructions:impact("before";"after")})
