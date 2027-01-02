. as $r |
[ {id:"frontier-sharing",body:({
       profile,workers,runs,decls,roots,timing,
       applications:.summary.calls,syntax:.summary.syntactic_repeats,matching:.summary.projected_repeats,
       changed_values:.summary.values,unit:"calls incl retries",measured_hits:false,
       top:[.modules[]|[.module,.heads[0][0],.steps[0][0]]],
       next:["frontier-partition","frontier-hot","frontier-operations","frontier-projection"]})},
  {id:"frontier-partition",body:{
       profile,workers,runs,decls,roots,timing,resets,summary,rows,columns,groups,
       modules:[.modules[]|[.module,.summary.calls,.summary.syntactic_repeats,.summary.projected_repeats]]}},
  {id:"frontier-hot",body:{
       unit:"sum over 8 runs per module",heads:["constant","eval_app","application"],
       steps:["declaration","step_on","attempt","push_node","compare_new"],
       filters:["eval_app+application>400 each","step_on>=2000 or attempt>1 each"],
       modules:[.modules[]|{module,heads:.heads[:4],steps:.steps[:4]}]}},
  {id:"frontier-operations",body:{
       counters,unit:"calls incl retries",aggregation:"sum over 8 runs per module",
       max_worker:"sum of per-run maxima per counter",modules:[.modules[]|{module,decls,totals,max_worker}]}},
  {id:"frontier-projection",body:{
       base:["run","worker","operation","expression ID"],
       refine:["Hc.clear epoch","infer mode","relevant level ID","ordered live value IDs"],
       operation:["eval_app","application"],category:"longest matching prefix among earlier visits",
       width:"0..61",skipped:0,collision_check:"all words",decision:"diagnostic",measured_hits:false,
       model:"bench/shared/Projection.lean",lemmas:["projected","refinement"],
       implementation:"bench/shared/meter.blood",source:"bench/retention/owners.json[0:16]",
       verify:["make","-f","bench/shared/Makefile","verify-shared"],
       report:["make","-s","-f","bench/shared/Makefile","shared-report"]}} ]
