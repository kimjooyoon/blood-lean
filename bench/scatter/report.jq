def valid: type=="number" and .>=0 and .==floor;
def mask: [.start,.end,.slots,.scale];
def fixed:
    .rows|length==8 and .[0].start==0 and
    all(.[]; (all(.[];valid)) and .end>.start and .slots==8192 and .scale==4 and
        .fallback==0 and .resets==0 and .keys<=.writes and .writes<=.lookups and
        .values>=.revalues and .types>=.retypes and .evictions>=.suffix and
        .evictions>=.evicted_types and .evictions<=.writes and
        .keys<=.types+.values-.retypes-.revalues and .keys>=.types-.retypes and .keys>=.values-.revalues and
        .writes==.zero+.one+.two+.three+.four) and
    (. as $r|all(range(1;8); $r[.].start==$r[.-1].end));
def check($pin):
    .sha256==$pin.sha256 and (.variants|map(.mode))==[range(16)] and
    (.variants|map(.rows|map(mask))|unique|length)==1 and
    all(.variants[]; fixed and .rows[-1].end==$pin.decls);
def total: [(map(.lookups)|add), (map(.writes)|add), (map(.evictions)|add), (map(.suffix)|add),
            (map(.retypes)|add), (map(.revalues)|add), (map(.retypes+.revalues)|add)];
def table: map([.[0].mode]+([.[].rows[]]|total));
def minimum: min_by([.[-1],.[0]])[0];
. as [$pins,$a,$b] |
if length!=3 or $pins.workers!=8 or ($pins.rows|map(.module))!=["Chain","Budget"] or
   ($a|check($pins.rows[0])|not) or ($b|check($pins.rows[1])|not)
then error("scatter_scope") else
([$a.variants,$b.variants]|transpose|table) as $rows |
($rows|minimum) as $best |
if $best!=13 then error("scatter_selection") else
{profile:"bounded",candidate:"scatter",instrumented:true,timing:false,roots:false,
 workers:8,slots:8192,bytes_per_slot:32,bytes:2097152,
 columns:["mode","lookups","writes","evictions","same_prefix","retypes","revalues","repeats"],
 rows:$rows,selected:$best,repeat_change_ppm:(($rows[$best][-1]/$rows[0][-1]-1)*1000000|round),
 modules:[range(2) as $i | (.[$i+1].variants|map([.])|table) as $r |
   ($pins.rows[$i]|{module,sha256,decls}) + {min:($r|minimum),before:$r[0],after:$r[$best]}]}
end end
