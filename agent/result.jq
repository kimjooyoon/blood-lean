def positive: type == "number" and . > 0 and . == floor;
def samples: type == "array" and length == 9 and all(.[]; positive);
def median: sort | .[4];
def frame: .calls == 1 and (.request_bytes | positive) and (.response_bytes | positive);
def wtn: .module == "Chain" or .module == "Budget";
def pinned($p):
    .module == $p.module and .n == $p.roots and .export_sha256 == $p.export_sha256 and
    .rows_sha256 == $p.rows_sha256 and .oracle_sha256 == $p.oracle_sha256 and
    .accepted == $p.accept and .rejected == $p.reject;
def valid:
    (.n | positive) and .n <= 256 and (.decls | positive) and .decls >= .n and
    .n * .n == .cells and .cells == .accepted + .rejected and
    (.previous_inferences | positive) and .previous_inferences % .n == 0 and .previous_inferences <= .cells and
    (.target_classes | positive) and (.donor_classes | positive) and
    .target_classes <= .n and .donor_classes <= .n and
    .target_classes * .n >= .previous_inferences and .donor_classes * .n >= .previous_inferences and
    .comparisons == .target_classes * .donor_classes and
    (.inferences | positive) and .inferences >= .donor_classes and .inferences <= .comparisons and
    .inferences * .n <= .donor_classes * .previous_inferences and
    .asymmetric >= 0 and .asymmetric <= ([.accepted, .rejected] | min) and
    (.individual_ns | samples) and (.previous_ns | samples) and (.grouped_ns | samples) and
    .median_x == ((.individual_ns | median) / (.grouped_ns | median)) and
    .plain_bytes == (2 + .n * (.n + 3)) and (.packed_bytes | positive) and
    (.previous_packed_bytes | positive) and .packed_bytes <= .previous_packed_bytes and
    (.format == "flip" or .format == "hex" or (.format == "groups" and .asymmetric == 0)) and
    (.mcp | frame) and .mcp.response_bytes > .packed_bytes and
    (if wtn then (.named | frame) else .named == {calls:0,request_bytes:0,response_bytes:0} end);
def paired_wins:
    . as $run | [range(.grouped_ns|length) |
        select($run.grouped_ns[.] < $run.previous_ns[.])] | length;
def total:
    {cells:map(.cells)|add,accepted:map(.accepted)|add,rejected:map(.rejected)|add,
     asymmetric:map(.asymmetric)|add,comparisons:map(.comparisons)|add,
     previous_inferences:map(.previous_inferences)|add,inferences:map(.inferences)|add,
     pairs:map(.previous_ns | length)|add,wins_vs_previous:map(paired_wins)|add,
     previous_ns:map(.previous_ns | median)|add,previous_packed_bytes:map(.previous_packed_bytes)|add,
     individual_ns:map(.individual_ns | median)|add,grouped_ns:map(.grouped_ns | median)|add,
     plain_bytes:map(.plain_bytes)|add,packed_bytes:map(.packed_bytes)|add,
     calls:map(.mcp.calls)|add,request_bytes:map(.mcp.request_bytes)|add,
     response_bytes:map(.mcp.response_bytes)|add}
    | . + {vs_previous_x:(.previous_ns/.grouped_ns),speed_x:(.individual_ns/.grouped_ns),inference_x:(.cells/.inferences),
           payload_x:(.plain_bytes/.packed_bytes),wire_bytes:(.request_bytes+.response_bytes)};
. as $runs |
if (type != "array") or
   (length != ($pins[0] | length) and
    ($key != "public" or map(.module) != ($pins[0] | map(select(wtn | not) | .module)))) or
   any(range(length); . as $i | ($runs[$i] | pinned($pins[0][$i]) and valid | not))
then error("transfer_report")
elif $key == "total" then total
elif $key == "wtn" then map(select(wtn)) | total
elif $key == "public" then map(select(wtn | not)) | total
elif $key == "all" then .
else .[] | select(.module == $key)
end
