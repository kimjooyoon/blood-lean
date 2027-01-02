def nanos: (.wall_time*1000000000+0.5|floor);
. as [$t,$p,$g] |
$raw[0] as $src |
($p.cases|INDEX(.name)) as $by_name |
($src.results|map(select(.checker==$g.order[1] and $by_name[.test]!=null))) as $peer |
[$peer[] | . as $r | $by_name[.test] as $a |
    {name:.test,peer_run:.github_run_id,wall_ns:[$a.new_ns,nanos],instructions:[$a.after,.instructions],
     peak_bytes:[$a.new_rss,.max_rss],gap_ns:($a.new_ns-nanos)}] as $rows |
($rows|map(select(.gap_ns>0))|sort_by(-.gap_ns,.name)) as $positive |
($positive|map(.gap_ns)|add//0) as $deficit |
([range(0;($positive|length)+1)|. as $i|select(([$positive[:$i][].gap_ns]|add//0)>=$t.wall_ns.must_save)]|first) as $k |
if $g.mathlib or $g.published_rank or $g.run!=$p.runs[1] or $g.run!=$t.run or $g.run!=$src.meta.github_run_id or
   $g.order!=["blood-lean",$t.wall_ns.peer] or $g.candidates!=$t.candidates or $g.complete!=$t.complete or
   $g.position!=$t.wall_ns.position or $g.matched!=$p.matched or ($peer|length)!=$g.matched or
   ($rows|map(.name)|sort)!=($by_name|keys) or $g.same_run!=($rows|map(select(.peer_run==$g.run))|length) or
   $g.peer_runs!=($rows|map(.peer_run)|unique) or $g.wins!=($rows|map(select(.gap_ns<0))|length) or
   $g.ties!=($rows|map(select(.gap_ns==0))|length) or $g.total_gap_ns!=$deficit or
   $g.top!=$positive[:5] or $g.must_save_ns!=$t.wall_ns.must_save or $g.min_cases_to_beat_at_peer_time!=$k or
   $g.wall_ns!=[$t.wall_ns.total,$t.wall_ns.best] or ($rows|map(.wall_ns[1])|add)!=$t.wall_ns.best
then error("gap") else true end
