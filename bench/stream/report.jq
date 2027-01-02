def change($a;$b):
  {before:$a, after:$b, ratio:($a/$b), change_ppm:((($b-$a)*1000000/$a)|round)};
. as [$wt,$ph,$full,$a,$b,$p,$r,$check] |
if (
    ($a.revisions==$b.revisions) and ($a.revisions[1]=="e642869f50d8ff521cbc2be570c80afc3cdd6b32") and
    ($a.patch==$b.patch and $a.patch==$p.patch and $p.patch==$r.patch) and
    ($a.source==$b.source and $a.source==$r.source) and
    ($a.compiler==$r.compiler and $a.cpu==$r.cpu and $a.os==$r.os) and
    ($p.runs|all(.source_sha256==$r.source and .compiler==$r.compiler and .cpu==$r.cpu and .input_sha256==$r.input)) and
    ($check.binary==$r.binaries[1]) and ($check.archive+$check.added+$check.accepted==505) and
    ($check.binders==1456 and $check.mathlib and $check.masks==2109440) and
    ($wt.module=="total" and $wt.runs==224 and $wt.pairs==32 and $wt.decls==3525 and $wt.roots==24)
) then
  {
    official:false, control:696, candidate:"stream", cpu:$r.cpu,
    wtn:{decls:$wt.decls,roots:$wt.roots,runs:$wt.runs,pairs:$wt.pairs,wins:$wt.wins,
         ns:change($wt.pr696_ns;$wt.trial_ns),ns_695_to_696:change($wt.pr695_ns;$wt.pr696_ns),
         lean_ns:$wt.lean_ns,vs_lean:$wt.vsLean,vs_695:$wt.vs695},
    mathlib:{pairs:$full.pairs,wall_wins:$full.wall_wins,instruction_wins:$full.instruction_wins,
        ns:change($full.wall_ns[0];$full.wall_ns[1]),
        instructions:change($full.instructions[0];$full.instructions[1]),
        peak_rss_bytes:change($full.peak_rss[0];$full.peak_rss[1])},
    phases:{checked:838926,read_ns:change($ph[0].read_ns;$ph[1].read_ns),
        kernel_ns:change($ph[0].kernel_ns;$ph[1].kernel_ns),
        parse_instructions:change($ph[0].parse_retired;$ph[1].parse_retired),
        peak_bytes:change($ph[0].peak_bytes;$ph[1].peak_bytes)},
    check:($check|del(.binary))
  } | if $key=="all" then . elif has($key) then .[$key] else error("stream_key") end
else error("stream_inputs") end
