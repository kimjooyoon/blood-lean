INDEX(.id) as $p |
$p["witness-score"].body as $s |
$p["witness-omit"].body as $o |
$p["witness-wtn"].body as $w |
$p["witness-audit"].body as $a |
if $s.run!=$o.runs[1] or $s.matched!=$o.matched or $s.mathlib!=false or $s.published_rank!=false or
   $s.vs[0].base!=$p["witness-scope"].body.baseline or
   $w.official!=false or $a.reused!=$a.exact or $a.reused<1
then error("result_scope") else
    {id:"witness-result",body:{
        pr:($s|{run,rev,matched,mathlib,correct,eligible,positions,delta:.vs[0]}),
        wall:($o.wall_ns|{wins,positive_without_one}),
        wtn_local:($w|{decls,roots,vs_lean,vs_parent:.x,met}),
        audit_local:($a|{reused,exact})}} as $row |
    if ($row.body|tojson|utf8bytelength)>512 then error("result_bytes") else
        [.[0],$row]+.[1:] | .[0].body.next=map(.id)[1:]
    end
end
