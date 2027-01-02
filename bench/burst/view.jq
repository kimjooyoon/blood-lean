def avg: add / length | floor;
def scale($a;$b): ($a * 10000 / $b | round) / 10000;
def source: {v,official,stream,cpu,os,compiler,sha256,archive,baseline,candidate,order};
def checks($raw;$data):
  [$raw.before,$raw.after] as $runs |
  ($runs|map(.wall_ns|avg)) as $wall |
  ($runs|map(.instructions|avg)) as $work |
  ($runs|map(.max_rss|max)) as $rss |
  ($runs|all(.exit==[0,0])) and
  $data=={official:false,stream:true,repeats:2,mean_wall_ns:$wall,mean_instructions:$work,peak_bytes:$rss,
    elapsed_x:($wall[0]/$wall[1]),instructions_x:($work[0]/$work[1]),peak_after_over_before:($rss[1]/$rss[0])};
. as [$a,$b,$s,$t,$old,$new,$math] |
if ($a|source)!=($b|source) or $a.archive!=$math.archive or $a.sha256!=$math.sha256 or
   $a.baseline!=$old.prefilled.arena or $a.candidate!=$new.arena or
   ([$new.cases[]|select(.name=="mathlib" and .sha256==$a.sha256 and .exit==0)]|length)!=1 or
   $a.before.wall_ns==$b.before.wall_ns or $a.after.wall_ns==$b.after.wall_ns or
   ([$a,$b]|any((.peak_footprint|length)!=4)) or
   (checks($a;$s)|not) or (checks($b;$t)|not)
then error("burst_scope") else
  [[$a.before,$b.before],[$a.after,$b.after]] as $runs |
  ($runs|map(map(.wall_ns)|add|avg)) as $wall |
  ($runs|map(map(.instructions)|add|avg)) as $work |
  ($runs|map(map(.max_rss)|add|max)) as $rss |
  ([$a,$b]|map(.peak_footprint)|[([.[]|.[0],.[3]]|max),([.[]|.[1],.[2]]|max)]) as $memory |
  {official:false,feed:$feed,scope:"mathlib.stream.full",profiles:["pipe","burst"],n:4,
    mean_wall_ns:$wall,elapsed_x:scale($wall[0];$wall[1]),mean_instructions:$work,instructions_x:scale($work[0];$work[1]),
    max_rss_bytes:$rss,peak_footprint_bytes:$memory}
end
