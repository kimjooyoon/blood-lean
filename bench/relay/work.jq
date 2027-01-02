def id($profile): $profile+"-"+(.module|ascii_downcase);
def condensed($trace;$order):
    . as $row |
    $trace.inputs[]|select(.module==$row.module and .sha256==$row.sha256) as $t |
    $t.probes[1:] as $samples |
    if ($samples|length)!=6 or any($samples[]; .[0]<0 or .[0]>=$row.after.declarations or .[1]<=0 or .[2]<.[1])
    then error("trace") else
    {id:($row|id($order[1])),body:{module:$row.module,order:$order,serial:{ticks:[$row.before.ticks,$row.after.ticks],
        nodes:[$row.before.nodes,$row.after.nodes],columns:["id","name","ticks","nodes"],
        top:[$row.after.top[:3][]|[.id,.decl,.ticks,.nodes]]},
        trace:{workers:8,warmup:1,columns:["id","slowest_ns"],slowest:[$samples[]|.[0:2]]}}} end;
. as [$pages,$data,$trace,$kernel] |
$pages[0].id as $profile |
[$data.inputs[]|condensed($trace;$data.order)] as $details |
if $trace.binary!=$kernel.binaries[3] or $trace.workers!=8 or $trace.warmup!=1 or $trace.scope!="parallel trace" or
   $data.unit!="Hc.step_on calls" or $data.repeats!=2 or ($details|length)!=2 or
   $pages[0].body.order!=$data.order or $data.order[1]!=$profile or
   ($details|map(.id))!=[($profile+"-chain"),($profile+"-budget")] or
   any($data.inputs[]; .after.declarations!=.before.declarations or .after.fallback!=0 or .before.fallback!=0 or
       .after.retries!=0 or .before.retries!=0 or .after.top!= (.after.top|sort_by(-.ticks,.id)))
then error("weights") else
    ($pages+[{id:($profile+"-work"),body:{unit:$data.unit,scope:$data.scope,serial_repeats:$data.repeats,
        trace:"parallel diagnostic",excluded_from_speed:true,next:($details|map(.id))}}]+$details) |
    .[0].body.next=map(.id)[1:]
end
