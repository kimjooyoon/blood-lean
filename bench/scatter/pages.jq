. as [$s,$h,$r,$proof,$joint] |
if $s.official or $s.submitted or $s.order!=["bounded","scatter"] or $r.selected!=$s.fixed.selected or
   ($h.rows|map(.module))!=["Chain","Budget","Mathlib"] then error("scatter_graph") else
[ {id:"bounded-scatter",body:($s|{order,official,submitted,both_modules_faster,
      fixed_repeats:.fixed.repeats,
      wtn:(.wtn|{ns,lean_ns,decls,roots,wins,pairs,met}),
      mathlib:(.mathlib|{n,ns,instructions,rss}),
      next:["bounded-scatter-wtn","bounded-scatter-lib","bounded-slots","bounded-stacks"]})},
  {id:"bounded-scatter-wtn",body:($s|{order,official,submitted,both_modules_faster,platform,wtn,
      unit:"kernel + roots",suite:.checks.cases,next:"bounded-batches"})},
  {id:"bounded-batches",body:($joint|{units,order,same_scored_binaries,auxiliary:(.auxiliary|del(.hashes)),groups:([.pilot,.repeat,.all] |
     map({runs,ns,pairs,wins,x,lean_x})),labels:["pilot","repeat","pooled"],official:false})},
  {id:"bounded-scatter-lib",body:($s|{order,official,submitted,platform,mathlib,
      unit:"wall ns, ARM64 instructions, max RSS bytes",stream:"zstd + FIFO",verify})},
  {id:"bounded-slots",body:{order:$s.order,fixed:$s.fixed,modules:[$r.modules[]|[.module,.before[-1],.after[-1]]],
      unit:"recomputed types + values",evidence:$s.evidence,next:"bounded-proof"}},
  {id:"bounded-proof",body:($proof + {
      scope:"slot model",verify:["make","-s","-f","bench/scatter/Makefile","scatter-proof"],
      negative_cli:[".build/scatter/negatives","<export.ndjson>","<root>","..."]})},
  {id:"bounded-stacks",body:($h|{profile,host,tool,unit,scope,report_min,symbols,timing,
      rows:[.rows[] | {module,period_ms,reported_Hc,top}],
      run:["make","-s","-f","bench/scatter/Makefile","scatter-stacks"]})}]
end
