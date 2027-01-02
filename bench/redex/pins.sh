case "$profile" in
    redex) first=696; second=696@cde720ff0cf2; run=53247125650 ;;
    fold) first=696@cde720ff0cf2; second=696@dfbe33bab5ce; run=53250837005 ;;
    *) exit 2 ;;
esac
d=bench/$profile
out=.build/$profile
tool=.build/round/compare
