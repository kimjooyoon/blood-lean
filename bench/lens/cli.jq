def median: sort | (length/2|floor) as $m | ((.[$m-1]+.[$m])/2|floor);
def runs: [range(16) as $r|range(2) as $i|8+(($r+$i)%2)*2];
def ok($i):
    $wtn[0][$i] as $info |
    .module==$info.module and .sha256==$info.sha256 and .decls==$info.results[0].decls and
    .roots==$wire[0].inputs[$i].root.calls and .decls>=1024 and
    ($info.results[0].expressions|.>=65536 and .<131072) and
    (.first|map(.workers))==[8,10] and (.runs|map(.workers))==runs and
    all((.first+.runs)[]; ([.wall_ns,.instructions,.footprint,.rss]|all(.[];type=="number" and .>0 and floor==.)));
def pairs: [range(0;length;2) as $i|.[$i:$i+2]|sort_by(.workers)|.[0].wall_ns>.[1].wall_ns]|map(select(.))|length;
def row:
    group_by(.workers) | map({workers:.[0].workers,wall_ns:(map(.wall_ns)|median),
        instructions:(map(.instructions)|median),footprint:(map(.footprint)|max),rss:(map(.rss)|max)});
def ratio: .*10000|round/10000;
if length!=2 or (.[0]|del(.groups))!=(.[1]|del(.groups)) or
    .[0].before==.[0].after or .[0].official!=false or
    any(.[];(.groups|length)!=2 or (.groups as $g|any(range(2);. as $i|($g[$i]|ok($i)|not)))) or
    (.[0].groups as $a|.[1].groups as $b|any(range(2);. as $i|$a[$i].runs==$b[$i].runs))
then error("cli_scope") else
    (map(.groups)|transpose|map({module:.[0].module,first:map(.first|map(.wall_ns)),
        batches:map(.runs|row|map(.wall_ns)),wins:(map(.runs)|add|pairs),results:(map(.runs)|add|row)})) as $modules |
    ([0,1]|map(. as $i | [$modules[].results[$i]] | {workers:.[0].workers,wall_ns:(map(.wall_ns)|add),
        instructions:(map(.instructions)|add),footprint:(map(.footprint)|max),rss:(map(.rss)|max)})) as $total |
    {scope:"replay --scope",cpu:.[0].cpu,official:false,metric:"sum of medians",first_included:false,
        pairs_per_module:32,counters:"separate processes",memory:"max bytes",modules:$modules,total:$total,
        wall_x:($total[0].wall_ns/$total[1].wall_ns|ratio),work_ratio:($total[1].instructions/$total[0].instructions|ratio),
        footprint_ratio:($total[1].footprint/$total[0].footprint|ratio)} end
