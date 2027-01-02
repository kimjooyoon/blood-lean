def loads($key; $cuts):
  . as $rows | [range(1; $cuts|length) as $i |
    $rows[$cuts[$i-1]:$cuts[$i]] | map(.[$key].reads+1) | add];
def pass($key; $original):
  . as $rows | $original.cuts as $cuts |
  (max_by([.[$key].reads, -.id])) as $peak |
  {cuts:$cuts, predicted:(loads("serial";$cuts)|max),
   loads:loads($key;$cuts),
   total:($original.total | with_entries(.key as $field | .value=($rows|map(.[$key][$field])|add))),
   peak:$peak[$key].reads, peak_id:$peak.id};
def changes($sign):
  map(select((.current.reads-.balanced.reads)*$sign > 0)) |
  sort_by([(.balanced.reads-.current.reads)*$sign,.id])[:3];
$base[0] as $b |
if map(.id) != [range($b.decls)] then error("row_order") else . end |
$b + {plan:{serial:pass("serial";$b.plan.serial), current:pass("current";$b.plan.current),
            balanced:pass("balanced";$b.plan.balanced), gains:changes(1), losses:changes(-1),
            row:[],digest:$b.plan.digest}}
