INDEX(.id) as $p |
$p["fields-score"].body as $s |
$p["fields-omit"].body as $o |
$p["fields-wtn"].body as $w |
$p["fields-groups"].body as $parts |
$p["fields-range"].body as $samples |
def speed: .wall_ns[0]/.wall_ns[1]*10000|round/10000;
$p["fields-target"].body as $t |
$gap[0] as $g |
$platform[0] as $x |
if $s.run!=$o.runs[1] or $s.matched!=$o.matched or $s.mathlib!=false or $s.published_rank!=false or
   $s.vs[0].base!=$p["fields-scope"].body.baseline or
   $x.order!=$w.order or $x.runs!=$o.runs or $x.matched!=$s.matched or
   $g.run!=$s.run or $g.matched!=$s.matched or $g.position!=$s.positions.wall or
   $g.order[1]!=$t.wall_ns.leader or $g.wall_ns!=[$s.wall_ns,$t.wall_ns.best] or
   $parts.runs!=$o.runs or $samples.samples[0][4]!=$w.vs_lean or $samples.decls!=$w.decls or
   $w.official!=false or $p["fields-result"].body.wtn.wins!=$w.wins
then error("result_scope") else
    {id:"fields-arena",body:{
        pr:($s|{run,rev,matched,mathlib,correct,eligible,positions,delta:.vs[0]}),
        wall:($o.wall_ns|{wins,positive_without_one,min_without_one_x:(.lower.x*10000|round/10000),
            accept_x:($parts.accept|speed),reject_x:($parts.reject|speed)}),
        peer:($g|{name:.order[1],same_run,need_ns:.must_save_ns,min_cases:.min_cases_to_beat_at_peer_time}),
        wtn_local:($w|{decls,roots,vs_lean:[$samples.samples[][4]],met})}} as $row |
    [.[0],$row]+.[1:]+[
        {id:"fields-platform",body:$x},
        {id:"fields-gap",body:($g|del(.top))},
        {id:"fields-slowest",body:{order:$g.order,columns:["input","gap_ns","ours_ns","peer_ns","ours_instructions",
            "peer_instructions","ours_rss","peer_rss","peer_run"],
            rows:[$g.top[]|[.name,.gap_ns,.wall_ns[],.instructions[],.peak_bytes[],.peer_run]]}}
    ] | .[0].body.next=map(.id)[1:] |
    if ($row.body|tojson|utf8bytelength)>512 or any(.[];.body|tojson|utf8bytelength>1024)
    then error("result_bytes") else . end
end
