def fifo: .table.rows[] | select(.module=="mathlib" and .hint==0);
[{id:"bounded-span",body:{
    order,official,submitted,change,
    wtn:(.wtn | {ns,lean_ns,decls,roots,wins,pairs,met}),
    mathlib:(.mathlib | {ns,n,instructions,rss}),
    index:(fifo|{block,expressions,bytes}),wtn_4k_sum:.table.wtn_sums[0].bytes,
    witnesses:.proof.rejected,
    next:["bounded-span-wtn","bounded-span-lib","bounded-feed","bounded-span-proof"]}},
 {id:"bounded-span-wtn",body:{order,official,submitted,change,platform,wtn,separate,raw:"bench/span/total.json"}},
 {id:"bounded-span-lib",body:{order,official,mathlib,platform,raw:"bench/span/library.json",
    rerun:["make","-s","-f","bench/span/Makefile","span-library"]}},
 {id:"bounded-feed",body:{order,official,slot_bytes:.table.slot_bytes,unit:.table.unit,
    field:.table.field,wtn_sums:.table.wtn_sums,fifo:fifo,corpus:.table.corpus,raw:"bench/span/extended.json",timing:false,
    rerun:["make","-s","-f","bench/span/Makefile","span-extended"]}},
 {id:"bounded-span-proof",body:{model,proof,checks,verify,
    source:"bench/span/copy.patch",scope:"index scheduling and table capacity",kernel_equivalence_proved:false}}]
