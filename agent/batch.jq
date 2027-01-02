def bytes: .request_bytes+.response_bytes;
def frame($n): .calls==$n and .request_bytes>0 and .response_bytes>0;
($runs[0] | length) as $count |
if ($count != 5 and $count != 3) or .sets != $count or .cells != ($runs[0]|map(.cells)|add) or .manifest_bytes<=0 or
   .single.request_bytes != ($runs[0]|map(.mcp.request_bytes)|add) or
   .single.response_bytes != ($runs[0]|map(.mcp.response_bytes)|add) or
   (.single|frame($count)|not) or (.single_start|frame(2*$count)|not) or
   (.bound|frame(1)|not) or (.bound_start|frame(2)|not) then error("batch_frames")
else {
    sets,cells,manifest_bytes,
    calls:[.single.calls,.bound.calls],requests:[.single.request_bytes,.bound.request_bytes],
    responses:[.single.response_bytes,.bound.response_bytes],
    wire:[(.single|bytes),(.bound|bytes)],
    wire_x:((.single|bytes)/(.bound|bytes)),
    with_start:[((.single|bytes)+(.single_start|bytes)),((.bound|bytes)+(.bound_start|bytes))],
    with_manifest:((.bound|bytes)+(.bound_start|bytes)+.manifest_bytes)
} end
