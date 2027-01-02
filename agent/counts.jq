def valid:
    .decls as $n |
    .partitions==8 and $n>0 and .exprs>0 and (.export_sha256|test("^[a-f0-9]{64}$")) and
    (.pass|map(.mode))==[0,1,2] and
    all(.pass[]; .checked==$n and .fallback>=0 and .inferences>0 and .evaluations>0 and
        .reads>=.misses and .misses>=.occupied and .occupied>=0 and
        .reused>=.prefix+.local_head and .reused<=.both and .arguments>=.reused and
        .arguments<=15*.reused and (if .mode==2 then .equal==.reused and .equal>0 else .equal==0 end)) and
    .pass[0].both==0 and .pass[1].reused>0;
def summary:
    {module,decls,exprs,baseline:.pass[0].evaluations,fused:.pass[1].evaluations,
     evaluations_saved:(.pass[0].evaluations-.pass[1].evaluations),
     lookups_saved:(.pass[0].reads-.pass[1].reads),
     reused:.pass[1].reused,prefix:.pass[1].prefix,recomputed:.pass[2].equal};
if map(.module)!=["golden","Chain","Budget","mathlib"] or any(.[];valid|not)
then error("fusion_counts")
elif $key=="all" then map(summary)
else .[]|select(.module==$key)|summary end
