if length!=6 then error("inputs") else . end |
. as [$suite,$agent,$stream,$pre,$old,$before] |
if ($suite!={archive:$old.archive,added:$old.added,binders:$old.binders} or
    $agent!=$old.tools or $stream.official!=false or $stream.stream!=true or
    $stream.cases!=$before.cases or $stream.bytes!=$before.bytes or ($stream.cases|length)!=10 or
    $pre.official!=false or $pre.arena!=$stream.arena or $stream.arena==$old.arena or
    $pre.sha256!=($stream.cases[]|select(.name=="mathlib")|.sha256) or
    $pre.exit!=0 or $pre.queued_bytes<=0 or $pre.instructions<=0 or $pre.peak_bytes<=0)
then error("pipe") else
    $suite+{tools:$agent,streamed:($stream.cases|length),bytes:$stream.bytes,prefilled:$pre}
end
