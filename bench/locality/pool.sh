#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
dir=bench/locality
a=$dir/samples.json
b=${1:-$dir/repeat.json}
sh "$dir/report.sh" wtn "$a" >/dev/null
sh "$dir/report.sh" wtn "$b" >/dev/null
jq -sce '
  def header: .runs |= map(del(.kernel_ns,.roots_ns,.load_ns,.identity_ns));
  def median: sort | (.[31]+.[32])/2;
  def costs: . as $m | [range(64)|$m.kernel_ns[.]+$m.roots_ns[.]];
  def result:
    (.[0]|costs) as $p | (.[1]|costs) as $q |
    if $p==$q then error("duplicate_sample") else . end |
    ($p+$q) as $t |
    [range(128)|select(.%4==0 or .%4==3)|$t[.]] as $a |
    [range(128)|select(.%4==1 or .%4==2)|$t[.]] as $b |
    {current:($a|median),balanced:($b|median),wins:([range(64)|select($b[.]<$a[.])]|length)};
  if length!=2 or (.[0]|header)!=(.[1]|header) then error("pool_header") else . end |
  . as $all | [range(3;5) as $i | [$all[].runs[$i]]|result] as $m |
  ($m|map(.current)|add) as $a | ($m|map(.balanced)|add) as $b |
  {official:false,scope:"wtn",modules:.[0].runs[3:]|map(.module),decls:.[0].runs[3:]|map(.decls)|add,
   roots:.[0].runs[3:]|map(.roots)|add,plan_time_included:false,
   recheck_ns:{current:$a,balanced:$b,wins:($m|map(.wins)|add),pairs:128,
   ratio:($a/$b),change_ppm:(1e6*($b/$a-1)|round)}}' "$a" "$b"
