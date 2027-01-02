def median:
    sort | (length/2|floor) as $m |
    if length==0 then error("empty") elif length%2==1 then .[$m]
    else ((.[$m-1]+.[$m])/2|floor) end;
def pos: type=="number" and .>0 and .==floor;
def samples($n): type=="array" and length==$n and all(.[];pos);
def ratio: .*10000|round/10000;
def schedule:
    [range(6) as $r | [0,1,5,2,4,3][] | 2*(1+((.+$r)%6))];
def pin($module):
    [$kernel[0].visits[]|select(.module==$module and .tool==3)|
        [.export_sha256,.checked,.roots,.interfaces]]|unique|
    if length==1 then .[0] else error("pin") end;
def valid_segment:
    .workers==(.segments|length) and .fallback==0 and
    (.segments|map(.count)|add)==.decls and (.segments|map(.nodes)|add)==.nodes and
    (.segments|map(.clears)|add)==.clears and (.segments|map(.fallback)|add)==.fallback and
    (.segments as $s|all(range($s|length); . as $i | ($s[$i].count|pos) and
        $s[$i].first==(($s[:$i]|map(.count)|add)//0))) and
    .support_max==[0,1,4,6,8,64] and .states==["miss","type","value","both"] and
    (.reads|length==6 and all(.[];length==4 and all(.[]; .>=0 and .==floor))) and
    .probes>=.spines and .spines>=.inserted and .inferred>=.with_value and
    .application_reads>=.reused and .short_arity_sum>=(.direct_arguments+.application_reads) and
    .nodes>=.inserted and .evaluated>=.uncached;
def valid_set:
    (.module as $m | if $m=="Mathlib" then .sha256==$lib[0].sha256 and .results[0].decls==838926
     else [.sha256,.results[0].decls]==pin($m)[:2] end) and
    .repeat==2 and (.results|map(.workers))==[2,4,6,8] and
    (.results|map([.decls,.expressions])|unique|length)==1 and all(.results[];valid_segment);
def valid_trial:
    pin(.module) as $p |
    .sha256==$p[0] and (.roots|length)==$p[2] and .roots==(.roots|unique) and
    (.visits|map(.workers))==schedule and
    (.lean|length)==2 and all(.lean[];.checked==$p[1] and
        ([.kernel_ns,.load_ns,.replay_ns]|all(.[];samples(3)))) and
    all(.visits[];.checked==$p[1] and .interface_decls==$p[3] and
        ([.kernel_ns,.load_ns,.identity_ns,.roots_ns]|all(.[];samples(7))) and
        ([.peak_bytes,.process_instructions,.max_rss]|all(.[];pos)));
def measure($workers):
    [.[].visits[]|select(.workers==$workers)] as $visits |
    {checked_ns:([$visits[]|range(7) as $i|.kernel_ns[$i]+.roots_ns[$i]]|median),
     load_ns:([$visits[].load_ns[]]|median),identity_ns:([$visits[].identity_ns[]]|median),
     instructions:($visits|map(.process_instructions)|median),
     footprint:($visits|map(.peak_bytes)|max),rss:($visits|map(.max_rss)|max)};
def combine:
    group_by(.module) | map(. as $samples |
       {module:.[0].module,roots:(.[0].roots|length),
        lean_ns:([.[].lean[].kernel_ns[]]|median),
        rows:[2,4,6,8,10,12]|map(. as $n | ($samples|measure($n))+{workers:$n})});
def sum_rows:
    . as $runs |
    ($runs|map(.lean_ns)|add) as $lean |
    [range(6) as $i | [$runs[].rows[$i]] |
        (map(.checked_ns)|add) as $t |
        {workers:.[0].workers,lean_ns:$lean,checked_ns:$t,vs_lean:($lean/$t|ratio),
         load_ns:(map(.load_ns)|add),identity_ns:(map(.identity_ns)|add),
         process_instructions:(map(.instructions)|add),footprint:(map(.footprint)|max),rss:(map(.rss)|max)}];
. as [$wtn,$library,$first,$second] |
($wtn+$library) as $all |
if ($all|map(.module))!=["Chain","Budget","Mathlib"] or any($all[];valid_set|not)
    or ($first|del(.trials))!=($second|del(.trials)) or $first.official!=false
    or [$first.reference,$first.checker]!=[$kernel[0].binaries[0],$kernel[0].binaries[-1]]
    or any([$first,$second][];(.trials|map(.module))!=["Chain","Budget"] or any(.trials[];valid_trial|not))
    or any(range(2);. as $i|$first.trials[$i].roots!=$second.trials[$i].roots or
        $first.trials[$i].lean==$second.trials[$i].lean or
        any(range(36);. as $j|$first.trials[$i].visits[$j].kernel_ns==$second.trials[$i].visits[$j].kernel_ns))
then error("lens_scope") else
    ($first.trials+$second.trials|combine) as $per |
    ($per|sum_rows) as $rows |
    {cpu:$first.cpu,batches:2,runs_per_module:84,lean_runs_per_module:12,official:false,
     modules:$per,total:$rows,per_batch:([$first,$second]|map(.trials|combine|sum_rows|map(.checked_ns))),
     fastest:($rows|min_by(.checked_ns)|.workers),goal_x:10000,
     achieved:($rows|any(.[];.vs_lean>=10000))} end
