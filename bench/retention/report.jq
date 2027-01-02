def natural: type=="number" and .>=0 and .<4294967296 and floor==.;
def contiguous($rows;$n): ($rows[0].start==0 and $rows[7].end==$n and all(range(1;8);. as $i|$rows[$i-1].end==$rows[$i].start));
def validate($ref):
    .rows as $r | .module==$ref.module and .sha256==$ref.sha256 and ($r|length)==40 and
    all(range(5); . as $k | contiguous($r[$k*8:$k*8+8];$ref.decls)) and
    all(range(40); . as $i | $r[$i] |
        (length==20 and all(.[]; natural)) and
        .scale==[1,2,4,8,16][($i/8|floor)] and .slots==2048*.scale and
        .start== $r[$i%8].start and .end== $r[$i%8].end and .end>.start and
        .resets==0 and .fallback==0 and .lookups>=.writes and .writes>=.keys and
        .keys>0 and .keys<=65536 and (.zero+.one+.two+.three+.four)==.writes and
        .types>=.retypes and .values>=.revalues and .types<=.writes and .values<=.writes and
        .types+.values-.retypes-.revalues>=.keys and .evicted_types<=.evictions and .evictions<.writes);
def counts:
    {bytes:(map(.slots)|add*32),lookups:(map(.lookups)|add),writes:(map(.writes)|add),
     types:(map(.types)|add),values:(map(.values)|add),retypes:(map(.retypes)|add),revalues:(map(.revalues)|add),
     evictions:(map(.evictions)|add),evicted_types:(map(.evicted_types)|add)} | .+{repeats:(.retypes+.revalues)};
def overall:
    map([.types,.values,.retypes,.revalues,.repeats,.lookups,.evictions,.evicted_types,.writes])|transpose|map(add) |
    {types:.[0],values:.[1],retypes:.[2],revalues:.[3],repeats:.[4],lookups:.[5],evictions:.[6],evicted_types:.[7],writes:.[8]};
.allocation as $p | .studies as $s |
if (.studies|length)!=2 or .replays!=16 or ($p.scales|length)!=8 or $p.total!=32 or ($p.scales|add)!=32 or
    ($p.price|natural|not) or ($p.penalties|length)!=8 or
    any(range(2);. as $i|$s[$i]|validate($pin[0].rows[$i])|not)
then error("capacity_trace") else . end |
[range(8) as $w|[range(5) as $k| [$s[].rows[8*$k+$w]]|
    (map(.retypes+.revalues)|add)+$p.price*.[0].scale]|min] as $mins |
[$s[]|.rows as $r |
   {module,base:($r[16:24]|counts),chosen:([$r[]|select(.scale==$p.scales[(.start as $n|$r[0:8]|map(.start)|index($n))])]|counts)}] as $fit |
if $p.penalties!=$mins or ($mins|add)!=$p.repeats+32*$p.price or
   ($fit|map(.chosen.repeats)|add)!=$p.repeats or any($fit[];.base.bytes!=.chosen.bytes or .base.bytes!=2097152)
then error("capacity_certificate") else
{instrumented:true,speed:false,roots:false,scope:"fixed ranges",workers:8,decls:($pin[0].rows|map(.decls)|add),
 replayed_ranges:.replays,slot_bytes:32,unit_slots:2048,choices:[1,2,4,8,16],budget:32,allocation:$p.scales,
 price:$p.price,lower_bound:(($mins|add)-32*$p.price),cost:"retypes+revalues",per_module_bytes:$fit[0].base.bytes,
 baseline:($fit|map(.base)|overall),chosen:($fit|map(.chosen)|overall),modules:$fit,
 sweep:[range(5) as $k | [$s[] | .rows[$k*8:$k*8+8] | counts] |
    {bytes:.[0].bytes,totals:overall}]} end
