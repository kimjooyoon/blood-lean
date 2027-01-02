def cert($rows;$key;$old;$new):
    .[$key] as $r |
    ($rows|map(.[$old])|add) as $a | ($rows|map(.[$new])|add) as $b |
    (if $a>$b then 1 elif $a<$b then -1 else 0 end) as $dir |
    ($rows|map({name,gain:((.[$old]-.[$new])*$dir),a:.[$old],b:.[$new]})|sort_by(-.gain,.name)) as $s |
    ($r.remove|length) as $k | $r.threshold as $t |
    if $r.before!=$a or $r.after!=$b or $r.margin!=($a-$b)*$dir or
       $r.faster!=(if $dir>0 then "after" elif $dir<0 then "before" else "tie" end) or
       $r.wins!=($s|map(select(.a>.b))|length) or $r.losses!=($s|map(select(.a<.b))|length) or
       $r.ties!=($s|map(select(.a==.b))|length) or ($s|unique_by(.name)|length)!=($rows|length) or
       $r.remove!=($s[:$k]|map(.name)) or $r.removed!=($s[:$k]|map(.gain)|add//0) or
       $r.excess!=($s|map([0,.gain-$t]|max)|add) or
       ($dir==0 and ($k!=0 or $r.without_largest!=[] or $t!=0)) or
       ($dir!=0 and ($k<1 or $k>($s|length) or $t!=$s[$k-1].gain or $t<=0 or
           $r.without_largest!=[$a-$s[0].a,$b-$s[0].b] or
           $r.excess+($k-1)*$t>=$r.margin or $r.excess+$k*$t!=$r.removed or $r.removed<$r.margin))
    then error("trim_certificate")
    elif $dir==0 then empty
    else
      ("sample_"+$key) as $id |
      "private def \($id) : List Int := \($s|map(.gain))\n"+
      "example (ys : List Int) (h : ys.Sublist \($id)) (v : \($id).sum ≤ ys.sum) : \($k) ≤ ys.length := by\n"+
      "  have p := Trim.minimum (xs := \($id)) (witness := \($id).take \($k)) (price := \($t)) (by decide) (List.take_sublist _ _) (by decide) (by decide)\n"+
      "  exact p.2 ys h v"
    end;
. as [$input,$result] | (if ($input|type)=="array" then $input else $input.cases end) as $rows |
if ($rows|length)!=$result.matched or $result.mathlib or $result.batches!=(if ($input|type)=="array" then 2 else 1 end)
then error("trim_scope")
else $result | cert($rows;"wall_ns";"old_ns";"new_ns"),cert($rows;"instructions";"before";"after")
end
