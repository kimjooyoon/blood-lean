def sum_medians($v;$side;$metric):
    [$v[]|.[$side][$metric] | if length!=3 then error("batch") else sort|.[1] end]|add;
if length!=2 or .[0]==.[1] or
   (map(.cases|map([.name,.sha256,.expected]))|unique|length)!=1 or
   any(.[].cases[]; . as $x|.before.checker!="frontier" or .after.checker!="bounded" or
       any((.before.exit[],.after.exit[]);.!=$x.expected))
then error("paired_inputs") else
[.[].cases[]] | group_by(.name) | map(. as $v |
    {name:.[0].name,sha256:.[0].sha256,expected:(.[0].expected|tostring),
     before:sum_medians($v;"before";"instructions"),after:sum_medians($v;"after";"instructions"),
     old_ns:sum_medians($v;"before";"wall_ns"),new_ns:sum_medians($v;"after";"wall_ns"),
     old_rss:(map(.before.max_rss[])|max),new_rss:(map(.after.max_rss[])|max)})
end
