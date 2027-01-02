[.[]|select(.ie!=null)] as $e |
([.[]|select(.str!=null)]|INDEX(.in)) as $names |
[.[] | select(.thm!=null) | .thm | .key=$names[.name|tostring].str.str] as $roots |
($roots|INDEX(.key)) as $theorems |
def args($key):
    $theorems[$key] as $root | $e[$root.value].app.arg as $id |
    if $id==null or $e[$root.type].app.arg!=$id or $e[$e[$root.type].app.fn].app.arg!=$id
    then error("reflexivity") else
      [$id|recurse($e[.].app.fn // empty)] |
      if length!=66 or $e[.[-1]].const==null then error("arity")
      else {head:.[-1],fields:(.[:-1]|reverse|map($e[.].app.arg))} end
    end;
[0,1,6,7,8,15,16,55,56,61,62,63,64] as $slots |
($rows|split("\n")[:-1]|map(split("\t"))) as $tests |
if $masks!=[{constructors:4,comparisons:504,masked:[31,32,32,31],payload_bits:63,marker_reads:8}] or
   ($roots|length)!=56 or ($theorems|length)!=56 or ($e|map(.ie))!=[range($e|length)] or
   $tests[0]!=["original","original","0"] or ($tests|length)!=53 then error("scope") else
[$tests[1:][] |
    . as [$base,$target,$code] |
    ($target|capture("^r(?<row>[0-3])slot(?<slot>[0-9]+)$")) as $index |
    ($index.slot|tonumber) as $slot | ($index.row|tonumber) as $row |
    (($slot+$row)%4) as $kind |
    args($base) as $x | args($target) as $y |
    if $base!="r\($row)base" or $x.head!=$y.head or
       [range(65)|select($x.fields[.]!=$y.fields[.])]!=[$slot] or
       ($code|tonumber)!=(if $kind<2 then 1 else 0 end)
    then error("single_field") else {slot:$slot,kind:$kind,accepted:($code=="0")} end] as $mutants |
if ($mutants|map([.slot,.kind])|sort)!=[$slots[] as $s | range(4)|[$s,.]]
then error("product") else
{profile:$profile,lean:.[0].meta.lean.version,export_sha256:$hash,decls:88,roots:56,arity:65,
 masks:$masks[0],slots_0_based:$slots,marker_bit:63,lane_width:8,changed_fields:1,
 domains:["Nat","Prop","Mark","Nat → Mark"],original:"accept",
 mutations:{accepted:($mutants|map(select(.accepted))|length),rejected:($mutants|map(select(.accepted|not))|length),
   accepted_by_domain:($mutants|group_by(.kind)|map(map(select(.accepted))|length))},
 checks:["kernel-ref","smoke-serial","arena-serial","arena-default"],timing:false,
 proof:"bench/inversion/Lanes.lean",source:"bench/inversion/source.blood",
 reference:"https://popl27.sigplan.org/details/POPL-2027-popl-research-papers/85/Definitional-Inversion-Without-Normalisation",
 verify:(if $profile=="scatter" then ["make","-s","-f","bench/scatter/Makefile","scatter-check"]
         else ["make","-s","-f","bench/inversion/Makefile","verify-inversion"] end)}
end end
