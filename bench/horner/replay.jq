def counters:
    ["steps","attempt","nodes","compare_new","eq_core","eq_proof","load","whnf_core",
     "type_new","const_type","eval_app","application","atom_here","constant_pair"];
def checked($count):
    length==8 and all(.[];
        .workers==8 and .decls==$count and .skipped==0 and
        (.per_worker|length)==112 and (.totals|length)==40 and
        (.totals as $n | $n[21]==0 and $n[14]>0 and $n[19]>0 and $n[20]>=$n[19] and
            $n[15]==($n[22:31]|add) and $n[14]==($n[22:40]|add)));
def fixed: map(.totals=.totals[0:16] + .totals[18:22] | .peak=.peak[0:16] + .peak[18:22]);
def sum: map(.totals)|transpose|map(add);
def histogram:
    {new:.[16],hits:.[17],total:(.[16]+.[17]),insert_bins:.[22:31],hit_bins:.[31:40]};
. as [$a,$b,$c,$d,$forced,$meta] |
if any($a,$c; checked($meta.rows[0].decls)|not) or any($b,$d; checked($meta.rows[1].decls)|not) or
    (($a+$b)|fixed)!=(($c+$d)|fixed) or
    $forced.arity!=51 or $forced.inserted!=($forced.arity*($forced.arity+3)) or
    $forced.paired!=$forced.inserted or $forced.replayed!=$forced.inserted or $forced.grown<=$forced.slots or $forced.cross!=540
then error("spine_replay") else
    (($a+$b)|sum) as $s | (($c+$d)|sum) as $t |
    {order:["bounded","horner"],runs:16,workers:8,decls:(($a+$b)|map(.decls)|add),roots:false,
     per_worker:{equal:true,rows:128,columns:counters,totals:$s[0:14]},
     timing:false,small:$s[14],insertions:$s[15],long_path:$s[18],inferred:$s[19],
     inferred_words:$s[20],reverse_mismatch:$t[21],bin_cap:8,
     probes:[($s|histogram),($t|histogram)],forced:$forced}
end
