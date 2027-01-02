def positive: type == "number" and . > 0 and . == floor;
def samples: length == 3 and all(.[]; positive);
def median: sort | .[1];
def frame: .calls == 1 and (.request_bytes | positive) and (.response_bytes | positive);
def wtn: .module == "Chain" or .module == "Budget";
def pinned($p):
    .module == $p.module and .n == $p.roots and .export_sha256 == $p.export_sha256 and
    .rows_sha256 == $p.rows_sha256 and .oracle_sha256 == $p.oracle_sha256 and
    .accepted == $p.accept and .rejected == $p.reject;
def valid:
    (.n | positive) and .n <= 256 and (.decls | positive) and .decls >= .n and
    .n * .n == .cells and .cells == .accepted + .rejected and
    (.inferences | positive) and (.inferences % .n == 0) and .inferences <= .cells and
    .asymmetric >= 0 and .asymmetric <= ([.accepted, .rejected] | min) and
    (.individual_ns | samples) and (.grouped_ns | samples) and
    .median_x == ((.individual_ns | median) / (.grouped_ns | median)) and
    .plain_bytes == (2 + .n * (.n + 3)) and (.packed_bytes | positive) and
    (.format == "flip" or .format == "hex" or (.format == "groups" and .asymmetric == 0)) and
    (.mcp | frame) and .mcp.response_bytes > .packed_bytes and
    (if wtn then (.named | frame) else .named == {calls:0,request_bytes:0,response_bytes:0} end);
def total:
    {cells:map(.cells)|add,accepted:map(.accepted)|add,rejected:map(.rejected)|add,
     asymmetric:map(.asymmetric)|add,inferences:map(.inferences)|add,
     individual_ns:map(.individual_ns | median)|add,grouped_ns:map(.grouped_ns | median)|add,
     plain_bytes:map(.plain_bytes)|add,packed_bytes:map(.packed_bytes)|add,
     calls:map(.mcp.calls)|add,request_bytes:map(.mcp.request_bytes)|add,
     response_bytes:map(.mcp.response_bytes)|add}
    | . + {speed_x:(.individual_ns/.grouped_ns),inference_x:(.cells/.inferences),
           payload_x:(.plain_bytes/.packed_bytes),wire_bytes:(.request_bytes+.response_bytes)};
. as $runs |
if length != ($pins[0] | length) or
   any(range(length); . as $i | ($runs[$i] | pinned($pins[0][$i]) and valid | not))
then error("transfer_report")
elif $key == "total" then total
elif $key == "wtn" then map(select(wtn)) | total
elif $key == "all" then .
else .[] | select(.module == $key)
end
