def positive: type=="number" and floor==. and .>0 and .<180000000000;
def middle: sort | length as $n | ((.[($n-1)/2|floor]+.[$n/2|floor])/2|floor);
def host: {v,official,source,revisions,cpu,os,compiler,lean,
    scored:[.binaries[0],.binaries[2],.binaries[3]]};
def valid($pins):
    .visits as $v | ($v|length)==64 and (.binaries|length)==4 and (.binaries|unique|length)==4 and
    all(.binaries[]; test("^[a-f0-9]{64}$")) and
    all(range(64); . as $i |
        ($i % 32 / 4|floor) as $r | ($i%4) as $j | ($i/32|floor) as $m |
        ($v[$i]) as $t |
        $t.tool==(if $r<4 then ($r+$j)%4 else ($r+3-$j)%4 end) and
        $t.module==$pins[$m].module and $t.export_sha256==$pins[$m].sha256 and
        $t.checked==$pins[$m].decls and $t.roots==[17,7][$m] and
        $t.workers==(if $t.tool==0 then 0 else 8 end) and
        $t.interfaces==(if $t.tool==0 then 0 else [152,168][$m] end) and
        ($t.peak_rss|positive) and ($t.ns|length)==7 and all($t.ns[];positive));
def summary:
    [.[].visits[]] as $rows |
    [0,2,3] | map(. as $tool|["Chain","Budget"]|map(. as $m |
        [$rows[]|select(.tool==$tool and .module==$m)|.ns[]]|middle)|add) as $ns |
    [range(0;($rows|length);4) as $i | ($rows[$i:$i+4]|sort_by(.tool)) as $group |
     [($group[2].ns|middle),($group[3].ns|middle)]] as $pairs |
    def paired_ratio($m):
      [range(0;($rows|length);4) as $i | select($rows[$i].module==$m) |
       ($rows[$i:$i+4]|sort_by(.tool)) as $g |
       (($g[2].ns|middle)*1000000/($g[3].ns|middle)|floor)] | middle;
    {runs:(($pairs|length)*7),ns:$ns,pairs:($pairs|length),
     paired_median_ppm:{Chain:paired_ratio("Chain"),Budget:paired_ratio("Budget")},
     peak_process_bytes:([2,3]|map(. as $t|[$rows[]|select(.tool==$t)|.peak_rss]|max)),
     wins:([$pairs[]|select(.[0]>.[1])]|length),
     x:($ns[1]/$ns[2]),lean_x:($ns[0]/$ns[2])};
. as [$pins,$initial,$r,$s,$confirmed] |
($initial+[$r,$s]) as $batches |
if ($initial|length)!=2 or ($batches|map(host)|unique|length)!=1 or
   ($initial|map(.binaries)|unique|length)!=1 or $r.binaries!=$s.binaries or
   ($batches|map([.visits[].ns])|unique|length)!=4 or
   ($initial|map(.patch)|unique|length)!=1 or $initial[0].patch==$r.patch or $r.patch!=$s.patch or
   any($batches[]; valid($pins.rows)|not)
then error("joint_inputs") else
{units:"kernel + roots ns",order:["lean","bounded","scatter"],same_scored_binaries:true,
 auxiliary:{name:"agent",included:false,changed:($initial[0].binaries[1]!=$r.binaries[1]),
     hashes:[$initial[0].binaries[1],$r.binaries[1]]},
 pilot:($initial|summary),repeat:([$r,$s]|summary),all:($batches|summary)} |
if .repeat.ns!=[$confirmed.lean_ns,$confirmed.bounded_ns,$confirmed.trial_ns] or
   .repeat.wins!=$confirmed.wins or .all.runs!=448
then error("joint_total") else . end end
