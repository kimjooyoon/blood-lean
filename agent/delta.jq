def math: [.cases[] | select(.name=="mathlib")] | if length==1 then .[0] else error("mathlib_count") end;
def med: sort | .[1];
def inputs_key: .cases|map([.name,.sha256,
  (if .expected==0 then "accept" elif .expected==1 then "reject" else .expected end)])|sort;
. as [$kernel,$merged,$board,$local,$raw,$transfers,$wire,$pool,$pr,$mac,$rs,$ad] |
($merged | math) as $m | ($local | math) as $a |
if ($raw.revisions != [$merged.baseline,$merged.candidate]) or ($merged.candidate != $board.ours.rev) or
   ($merged.results_sha256[1] != $board.results_sha256) or ($m.after != $board.ours.instructions) or
   ($m.after / 6000000000 != $board.ours.virtual_s) or ($m.sha256 != $a.sha256) or
   ($raw.patch != $local.patch) or ($raw.source != $local.source) or ($local.official != false) or
   ($pr.stage!="pull_request") or ($pr.mathlib!=false) or ($pr.baseline!=$merged.candidate) or
   ($pr.matched!=$pr.same_input) or ($mac.patch!=$local.patch) or ($mac.candidate!=$local.candidate) or
   (($pr|inputs_key)!=($mac|inputs_key)) or
   ($rs.stage!="pull_request" or $rs.mathlib!=false or $rs.runs[1]!=$pr.runs[1] or
    $rs.results_sha256[1]!=$pr.results_sha256[1] or $rs.candidate!=$pr.candidate or
    $rs.matched!=$rs.same_input or ($rs|inputs_key)!=($ad|inputs_key) or
    $rs.baseline==$rs.candidate or $rs.new_instructions!=$pr.new_instructions) or
   ($pool.module != "total") or ($pool.decls != $kernel.decls) or ($pool.roots != $kernel.roots) or
   ($pool.runs != 2*$kernel.runs) or ($pool.pairs != 2*$kernel.pairs) or
   ($kernel.module != "total") then error("delta_inputs") else
{
  arena:{pr:[691,695],utc:$board.timestamp,correct:$merged.correct,labeled:$merged.labeled,
    rank:$board.ours.rank,of:$board.checkers,leader_s:$board.leader.virtual_s,
    mathlib:{score_s:[($m.before/6000000000),$board.ours.virtual_s],
             wall_ns:[$m.old_ns,$m.new_ns],peak_bytes:[$m.old_rss,$m.new_rss]}},
  pull_request:($pr | {pr:[695,696],runs,candidate,mathlib,correct,labeled,matched,
    wall_ns:[.old_wall_ns,.new_wall_ns],instructions:[.old_instructions,.new_instructions],
    peak_bytes:[.old_peak_rss,.new_peak_rss],wall_x,instructions_x,rss_new_over_old}),
  resubmit:($rs|{stage,runs,baseline,candidate,mathlib,correct,labeled,matched,
    wall_ns:[.old_wall_ns,.new_wall_ns],instructions:[.old_instructions,.new_instructions],
    peak_bytes:[.old_peak_rss,.new_peak_rss],wall_x,instructions_x,rss_new_over_old}),
  local:{control:695,trial:$a.after.checker,host:$local.computer,
    mathlib:{wall_ns:[($a.before.wall_ns|med),($a.after.wall_ns|med)],
             instructions:[($a.before.instructions|med),($a.after.instructions|med)],
             peak_bytes:[($a.before.max_rss|max),($a.after.max_rss|max)]},
    wtn_kernel:$kernel,
    wtn_pooled:$pool,
    batch:$wire,
    transfers:($transfers | {cells,comparisons,previous_inferences,inferences,pairs,wins_vs_previous,vs_previous_x,speed_x,payload_x,calls,wire_bytes})}
}
end
