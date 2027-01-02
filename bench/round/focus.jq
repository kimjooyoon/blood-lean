def weight($k):
  if $k=="instructions" then .after
  elif $k=="wall_ns" then .new_ns
  elif $k=="saved" then [0,.before-.after]|max
  elif $k=="regressed" then [0,.after-.before]|max
  else error("metric") end;
def sum: map(.weight)|add//0;
. as $x | $input_data[0] as $d |
($d.cases|map({name,weight:weight($metric)})|map(select(.weight>0))|sort_by([-.weight,.name])) as $all |
($all|sum) as $total | ($x.selected|length) as $n |
($total*$pct/100|ceil) as $goal |
($x.runs==$d.runs and $x.metric==$metric and $x.cases==($d.cases|length) and
 $x.percent==$pct and $x.target==$goal and $x.total==$total and $x.covered>=$goal and
 $x.selected==$all[:$n] and ($x.selected|sum)==$x.covered and
 (if $n==0 then $goal==0 and $x.pivot==0 and $x.one_less_max==null
  else $x.pivot==$all[$n-1].weight and ($all[:$n-1]|sum)==$x.one_less_max and $x.one_less_max<$goal end))
