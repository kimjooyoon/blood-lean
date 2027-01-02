INDEX(.id) as $p |
$p["trail-score"].body as $s |
$p["trail-omit"].body as $o |
$p["trail-wtn"].body as $w |
$p["trail-audit"].body as $a |
if $s.run!=$o.runs[1] or $s.matched!=$o.matched or $s.mathlib!=false or $s.published_rank!=false or
   $s.vs[0].base!=$p["trail-scope"].body.baseline or
   $w.official!=false or $a.skipped_steps!=$a.replayed_steps or $a.segments<1
then error("result_scope") else
    {id:"trail-result",body:{
        pr:($s|{run,rev,matched,mathlib,correct,eligible,positions,delta:.vs[0]}),
        wall:($o.wall_ns|{wins,positive_without_one,min_x:(.lower.x*10000|round/10000)}),
        wtn_local:($w|{decls,roots,vs_lean,vs_parent:.x,met}),
        audit_local:($a|{segments,skipped_steps,replayed_steps})}} as $row |
    if ($row.body|tojson|utf8bytelength)>512 then error("result_bytes") else
        [.[0],$row]+.[1:] | .[0].body.next=map(.id)[1:]
    end
end
