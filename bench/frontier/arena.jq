def peer_key: sub("^nested-";"frontier-");
def eligible: .[3]==0 and .[4]==0 and .[5]==0 and .[7]!=null and .[8]!=null;
def against: {peer:.leader,peer_value:.best,position};
. as [$pages,$source,$gap,$job] |
($pages|INDEX(.id)) as $by |
$by["nested-linux"].body as $l |
$by["nested-target"].body as $t |
($source.rows|INDEX(.checker)) as $map |
[$pages[]|select(.id|startswith("nested-peers-"))|.body.rows[]] as $peers |
if $source.run!=$t.run or $source.run!=$l.runs[1] or $source.cases!=$l.matched or $source.mathlib or
    $source.published_rank or $source.complete!=$t.complete or $gap.run!=$source.run or
    $job.runs!=$l.runs or $job.after.n!=$l.matched or $l.correct[1]!=$job.labeled or
    ($source.rows|length)!=$t.candidates or ($map|keys)!=($peers|map(.[0])|sort) or
    ($source.rows|map(select(.complete and .other==0))|length)!=$source.fresh_complete or
    $map["blood-lean"].same!=$l.matched or $gap.same_run!=$map[$gap.order[1]].same or
    any($peers[]; . as $p | $map[$p[0]] as $x | ($p|eligible)!=$x.complete or
      $x.same+$x.other!=$l.matched or $x.same<0 or $x.other<0 or $x.same!=($x.same|floor) or $x.other!=($x.other|floor))
then error("run_coverage") else
  [{id:"frontier-arena",body:($l|del(.next) + {mathlib:false,candidates:$t.candidates,complete:$t.complete,
      fresh_complete:$source.fresh_complete,cpu_ns:$by["nested-rates"].body.cpu_ns,positions:{instructions:$t.instructions.position,
      wall_ns:$t.wall_ns.position,peak_bytes:$t.peak_bytes.position},
      wall_peer:$gap.order[1],peer_same_run:$gap.same_run,need_ns:$gap.must_save_ns,
      next:["frontier-target","frontier-gap","frontier-peers-1"]})},
   {id:"frontier-gap",body:($gap|del(.top) + {columns:["case","gap_ns","ours","peer"],
      rows:[.top[:3][]|[.name,.gap_ns,.wall_ns[]]]})}] +
  ($pages|map(.id|=peer_key |
     if .id=="frontier-linux" then .body.next|=map(peer_key)
     elif .id=="frontier-history" then .body.total=(.body.rows|length) | .body.rows|=.[-10:]
     elif .id=="frontier-target" then
       .body.fresh_complete=$source.fresh_complete |
       .body|=with_entries(if (.key=="instructions" or .key=="peak_bytes" or .key=="wall_ns")
         then .value|=(against + {ours,over_peer:.over_best}) else . end)
     elif .id|startswith("frontier-peers-") then
       .body.columns+=["same_run","reused"] | .body.mathlib=false |
       .body.rows|=map(. as $p | .+[$map[$p[0]].same,$map[$p[0]].other]) |
       if .body.next then .body.next|=peer_key else . end
     else . end)) end
