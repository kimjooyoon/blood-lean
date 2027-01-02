def nat: type=="number" and .>=0 and .<4294967296 and .==floor;
def endpoints($decls):
   .ends as $e|($e|length)>0 and ($e[-1]/16|floor)==$decls and
   all(range($e|length);. as $i | ($e[$i]|nat) and ($e[$i]%16)>=1 and ($e[$i]%16)<=8 and
       ($e[$i]/16|floor)>(if $i==0 then 0 else ($e[$i-1]/16|floor) end) and
       ($i==0 or $e[$i]%16!=$e[$i-1]%16));
def counts:
   length==10 and all(.[];nat) and .decls>=.stolen and .types>=.retypes and .values>=.revalues and
   .wraps<=8 and .peak_work>=.peak_repeats and .peak_repeats<=.retypes+.revalues and
   .peak_work<=.types+.values;
def totals(f): map(map(f))|transpose|map(add);
def wins(f): map(select((.[0]|f)>(.[1]|f)))|length;
. as [$owners,$observed,$fit,$pins] |
if ($owners|length)!=32 or ($observed|length)!=128 or
   any(range(32);. as $i|$pins.rows[($i%16/8|floor)] as $m | $owners[$i] |
       .sha256!=$m.sha256 or (endpoints($m.decls)|not) or
       .widths!=(if $i<16 then [range(8)|8192] else ($fit.allocation|map(.*$fit.unit_slots)) end))
then error("owner_capture") else . end |
[range(32) as $k|$observed[$k*4:$k*4+4]] as $rows |
if any(range(32);. as $i|$rows[$i] |
   any(.[];(counts|not) or .decls!=$pins.rows[($i/16|floor)].decls) or
   (map(.stolen)|unique|length)!=1 or .[0].wraps!=.[1].wraps or .[2].wraps!=0 or .[3].wraps!=0)
then error("owner_replay") else
{instrumented:true,speed:false,roots:false,workers:8,by:"observed worker assignment",
 captures:($owners|length),per_module_per_build:8,replays:($observed|length),decls:($rows|map(.[0].decls)|add),
 outside_home:($rows|map(.[0].stolen)|add),order:["frontier","retention","sorted_frontier","sorted_retention"],
 sorted:"counterfactual, same owners",wraps:($rows|totals(.wraps)),resets:($rows|totals(.resets)),
 repeats:($rows|totals(.retypes+.revalues)),fills:($rows|totals(.types+.values)),
 peak_fills:($rows|totals(.peak_work)),unit:"type or value newly stored",peak:"sum of per-run worker maxima",
 wins:{repeats:($rows|wins(.retypes+.revalues)),fills:($rows|wins(.types+.values)),peak:($rows|wins(.peak_work))}}
end
