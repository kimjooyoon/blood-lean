case "$profile" in
    redex) first=696; second=696@cde720ff0cf2; run=53247125650 ;;
    fold) first=696@cde720ff0cf2; second=696@dfbe33bab5ce; run=53250837005 ;;
    burst) first=696@dfbe33bab5ce; second=696@c4548072e920; run=53258454229 ;;
    nested) first=696@c4548072e920; second=696@d02eb47d0554; run=53262871318 ;;
    apart) first=696@d02eb47d0554; second=696@d594a7b643e9; run=53267220225 ;;
    route) first=696@d594a7b643e9; second=696@d200046e34b2; run=53269221619 ;;
    bounded) first=696@c761ad6d7d9e; second=696@c31f193bb9c6; run=53342593695 ;;
    frontier) first=696@ceb330395e54; second=696@c761ad6d7d9e; run=53331114787 ;;
    congruent) first=696@936a07093682; second=696@ceb330395e54; run=53320597627 ;;
    fields) first=696@f089416890a5; second=696@936a07093682; run=53312888782 ;;
    compose) first=696@8604785cb65b; second=696@f089416890a5; run=53300707456 ;;
    trail) first=696@889020eeebed; second=696@8604785cb65b; run=53294810211 ;;
    witness) first=696@5d9011a077d2; second=696@889020eeebed; run=53288944983 ;;
    pivot) first=696@d75211d6fd81; second=696@5d9011a077d2; run=53284309416 ;;
    relay) first=696@d200046e34b2; second=696@d75211d6fd81; run=53278897828 ;;
    *) exit 2 ;;
esac
d=bench/$profile
out=.build/$profile
tool=.build/round/compare
