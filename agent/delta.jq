def math: [.cases[] | select(.name=="mathlib")] | if length==1 then .[0] else error("mathlib_count") end;
def med: sort | .[1];
. as [$kernel,$merged,$board,$local,$raw,$transfers,$wire] |
($merged | math) as $m | ($local | math) as $a |
if ($raw.revisions != [$merged.baseline,$merged.candidate]) or ($merged.candidate != $board.ours.rev) or
   ($merged.results_sha256[1] != $board.results_sha256) or ($m.after != $board.ours.instructions) or
   ($m.after / 6000000000 != $board.ours.virtual_s) or ($m.sha256 != $a.sha256) or
   ($raw.patch != $local.patch) or ($raw.source != $local.source) or ($local.official != false) or
   ($kernel.module != "total") then error("delta_inputs") else
{
  arena:{pr:[691,695],utc:$board.timestamp,correct:$merged.correct,labeled:$merged.labeled,
    rank:$board.ours.rank,of:$board.checkers,leader_s:$board.leader.virtual_s,
    mathlib:{score_s:[($m.before/6000000000),$board.ours.virtual_s],
             wall_ns:[$m.old_ns,$m.new_ns],peak_bytes:[$m.old_rss,$m.new_rss]}},
  local:{control:695,trial:$a.after.checker,host:$local.computer,
    mathlib:{wall_ns:[($a.before.wall_ns|med),($a.after.wall_ns|med)],
             instructions:[($a.before.instructions|med),($a.after.instructions|med)],
             peak_bytes:[($a.before.max_rss|max),($a.after.max_rss|max)]},
    wtn_kernel:$kernel,
    batch:$wire,
    transfers:($transfers | {cells,speed_x,payload_x,calls,wire_bytes})}
}
end
