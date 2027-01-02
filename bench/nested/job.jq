def correct: select(.correctness!="either");
def reduced: {test,test_hash,status,correctness};
def result($keys):
  map(select(.test as $t|$keys|index($t))) |
  if length!=($keys|length) or any(.[];.instructions<=0 or .max_rss<=0 or .wall_time<=0)
  then error("coverage") else {n:length,ns:map(.wall_time*1000000000|round)|add,
      cpu_ns:map(.cpu_time*1000000000|round)|add,instructions:map(.instructions)|add,
      peak:map(.max_rss)|max} end;
($old[0].results|map(select(.checker=="blood-lean"))|sort_by(.test)) as $before |
(sort_by(.test)) as $after |
($base[0].cases|map(.name)) as $keys |
if ($keys|unique|length)!=51 or ($before|map(.github_run_id)|unique)!=[$base[0].runs[1]] or
   ($after|map(.github_run_id)|unique)!=[$run] or ($after|map(.checker)|unique)!=["blood-lean"] or
   ($after|unique_by(.test)|length)!=($after|length) or ($after|map(.checker_hash)|unique|length)!=1 or
   ($before|map(correct|reduced))!=($after|map(correct|reduced)) or
   ($after|map(correct)|length)!=496 or any($after[]|correct;.correctness!="correct")
then error("job_inputs") else
($before|result($keys)) as $a | ($after|result($keys)) as $b |
if $a.instructions!=$base[0].new_instructions or $a.peak!=$base[0].new_peak_rss or $a.ns!=$base[0].new_wall_ns
then error("baseline") else
{runs:[$base[0].runs[1],$run],labeled:($after|map(correct)|length),
 accepted:($after|map(correct|select(.status=="accepted"))|length),
 rejected:($after|map(correct|select(.status=="rejected"))|length),
 before:$a,after:$b,wall_x:($a.ns/$b.ns),work_x:($a.instructions/$b.instructions),rss_ratio:($b.peak/$a.peak)}
end end
