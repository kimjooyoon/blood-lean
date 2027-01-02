def avg($field): map(.[$field]) | add/length | round;
def ratio($x;$y): ($x*10000/$y|round)/10000;
. as [$trial,$input] |
$trial.samples as $s |
($s | map(select(.mode=="full"))) as $checked |
($s | map(select(.mode=="read"))) as $read |
if $trial.archive!=$input.archive or ($trial.binary|test("^[0-9a-f]{64}$")|not) or
    $trial.official!=false or $trial.pgo!=false or $trial.stream!=true or
    ($s|map(.mode))!=["read","full","full","read"] or
    ($s|map([.declarations,.expressions])|unique|length)!=1 or
    any($s[];.declarations<=0 or .expressions<=0 or .read_ns<=0 or .rss<=0 or .instructions<=0) or
    any($checked[];.check_ns<=0 or .workers!=8 or .theorems<=0 or .checked!=.declarations) or
    any($read[];.check_ns!=0 or .workers!=0 or .theorems!=0 or .checked!=0) or
    $checked[0].theorems!=$checked[1].theorems or
    ($read|avg("instructions"))>=($checked|avg("instructions"))
then error("phase_scope") else
    ($read|avg("instructions")) as $a |
    ($checked|avg("instructions")) as $b |
    ($checked|avg("read_ns")) as $load |
    ($checked|avg("check_ns")) as $verify |
    {official:false,pgo:false,input:"mathlib",stream:true,
     order:($s|map(.mode)),workers:$checked[0].workers,checked:$checked[0].checked,
     expressions:$checked[0].expressions,theorems:$checked[0].theorems,
     full_mean_ns:{read:$load,check:$verify},
     mean_instructions:{read:$a,full:$b,estimated_check:($b-$a),read_ratio:ratio($a;$b)},
     read_includes:["input wait","decode","environment"],estimate:"difference of process means"}
end
