INDEX(.id) as $p |
$p["compose-score"].body as $s |
$p["compose-omit"].body as $o |
$p["compose-wtn"].body as $w |
$p["compose-pairs"].body.all as $b |
$p["compose-audit"].body as $a |
if $s.run!=$o.runs[1] or $s.matched!=$o.matched or $s.mathlib!=false or $s.published_rank!=false or
   $s.vs[0].base!=$p["compose-scope"].body.baseline or
   $b.pairs!=$w.pairs or $b.wins!=$w.wins or $w.official!=false or $a.composed!=$a.restored or $a.composed<1
then error("result_scope") else
    {id:"compose-result",body:{
        pr:($s|{run,rev,matched,mathlib,correct,eligible,positions,delta:.vs[0]}),
        wall:($o.wall_ns|{wins,positive_without_one,min_x:(.lower.x*10000|round/10000)}),
        wtn_local:($w|{decls,roots,vs_lean,vs_parent:.x,met,pairs,wins,median_x:($b.ratio_ppm[1]/1000000)}),
        audit_local:($a|{composed,restored})}} as $row |
    if ($row.body|tojson|utf8bytelength)>512 then error("result_bytes") else
        [.[0],$row]+.[1:] | .[0].body.next=map(.id)[1:]
    end
end
