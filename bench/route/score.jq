def locali: sub("^nested-";"route-");
def rows: split("\n")|.[1:]|map(select(length>0)|split("\t"));
def rounded: .*10000|round/10000;
def delta($base;$now):
    {base:$base[0],wall_x:($base[1]/$now[1]|rounded),work_x:($base[2]/$now[2]|rounded),
     rss_ratio:($now[3]/$base[3]|rounded)};
def outcome($expected):
    map(select(.expected==$expected))|
    {n:length,wall_ns:[(map(.old_ns)|add),(map(.new_ns)|add)],instructions:[(map(.before)|add),(map(.after)|add)],
     peak_bytes:[(map(.old_rss)|max),(map(.new_rss)|max)]};
. as [$local,$linux,$pair] |
($linux|map(.id|=locali |
    if (.body.next|type)=="array" then .body.next|=map(locali)
    elif (.body.next|type)=="string" then .body.next|=locali else . end)) as $nodes |
($nodes|INDEX(.id)) as $pages |
$pages["route-linux"].body as $result |
$pages["route-target"].body as $rank |
$pages["route-history"].body.rows as $past |
($history|rows|map([.[1],(.[4:7][]|tonumber)])) as $raw |
($past|map(select(.[0]==$reference))) as $start |
$past[-1] as $now |
if $pair.mathlib!=false or $raw!=$past or ($start|length)!=1 or ($past|length)<3 or
   [$past[-2][0],$now[0]]!=$result.versions or
   $result.runs!=$pair.runs or $rank.run!=$result.runs[1] or $result.matched!=$pair.matched or
   $result.correct[1]!=($result.accepted+$result.rejected) or
   $result.wall_ns!=[$past[-2][1],$now[1]] or $result.instructions!=[$past[-2][2],$now[2]] or
   $result.peak_bytes!=[$past[-2][3],$now[3]] or
   $rank.wall_ns.ours!=$now[1] or $rank.instructions.ours!=$now[2] or $rank.peak_bytes.ours!=$now[3]
then error("route_score") else
{scope:"pull_request",mathlib:$pair.mathlib,published_rank:false,run:$rank.run,rev:$now[0],matched:$result.matched,
 correct:$result.correct[1],eligible:$rank.complete,candidates:$rank.candidates,
 positions:{wall:$rank.wall_ns.position,work:$rank.instructions.position,rss:$rank.peak_bytes.position},
 wall_ns:$now[1],instructions:$now[2],peak_bytes:$now[3],
 vs:[delta($past[-2];$now),delta($past[-3];$now),delta($start[0];$now)]} as $score |
($local+$nodes+[
    {id:"route-score",body:$score},
    {id:"route-groups",body:{runs:$result.runs,scope:$result.scope,accept:($pair.cases|outcome("accept")),
        reject:($pair.cases|outcome("reject"))}}]) |
.[0].body.next=map(.id)[1:]|
if any(.[];.body|tojson|utf8bytelength>=1024) then error("route_bytes") else . end end
