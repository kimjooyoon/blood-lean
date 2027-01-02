def check($left;$right;$s):
    .cases as $xs |
    ($xs|map(.[$left])|add) as $a |
    ($xs|map(.[$right])|add) as $b |
    [$xs[]|{omit:.name,before:($a-.[$left]),after:($b-.[$right])}|.x=(.before/.after)] as $runs |
    def close($u;$v): ($u|del(.x))==($v|del(.x)) and (($u.x-$v.x)|abs)<1e-12;
    ($runs|sort_by([.x,.omit])|first) as $minimum |
    ($runs|sort_by([-.x,.omit])|first) as $maximum |
    close($s.lower;$minimum) and close($s.upper;$maximum) and
    ($xs|map(select(.[$left]>.[$right]))|length)==$s.wins and
    ($xs|map(select(.[$left]==.[$right]))|length)==$s.ties and
    ($xs|map(select(.[$left]<.[$right]))|length)==$s.losses and
    ($runs|map(select(.before>.after))|length)==$s.positive_without_one;
. as [$d,$s] | $d |
.runs==$s.runs and .matched==$s.matched and .mathlib==$s.mathlib and
(.cases|length)==.matched and .matched>1 and
check("old_ns";"new_ns";$s.wall_ns) and check("before";"after";$s.instructions)
