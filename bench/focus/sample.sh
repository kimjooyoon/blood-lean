set -eu
export LC_ALL=C
bin=$1
file=$2
tmp=$(mktemp -d .build/stacks.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT
"$bin" "$file" > "$tmp/select"
id=$(jq -er '.id' "$tmp/select")
n=$(jq -er 'select(.median_ns>0) | [40000,(4000000000/.median_ns|ceil)] | min * 2 + 1' "$tmp/select")
"$bin" "$file" "$id" "$n" > "$tmp/run" &
pid=$!
if ! /usr/bin/sample "$pid" 4 1 -file "$tmp/trace" > "$tmp/log" 2>&1; then
    cat "$tmp/log" >&2
    wait "$pid"
    exit 1
fi
wait "$pid"
awk -f bench/focus/top.awk "$tmp/trace" > "$tmp/counts"
jq -Rnce --slurpfile s "$tmp/select" --slurpfile r "$tmp/run" '
  [inputs | split(" ") | {key:.[1],value:(.[0]|tonumber)}] | from_entries as $c |
  if $s[0].id!=$r[0].id or $s[0].export_sha256!=$r[0].export_sha256 or
     $s[0].checked!=$r[0].checked or ($c|length)<2 or $c.TOTAL<=0 then error("profile")
  else $s[0]+{sampled_reps:$r[0].reps,frames:$c.TOTAL,
     self:($c|del(.TOTAL)|to_entries|sort_by(-.value,.key)|.[:10]|from_entries)}
  end' < "$tmp/counts"
