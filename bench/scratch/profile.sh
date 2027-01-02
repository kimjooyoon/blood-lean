case "$profile" in
    scratch|rows|agent|stream|admission) ;;
    *) exit 2 ;;
esac
out=.build/$profile
src=bench/$profile
case "$profile" in agent|stream|admission) src=agent ;; esac
verify_hashes() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum -c --status "$1"
    else
        shasum -a 256 -c -s "$1"
    fi
}
apply_kernel() {
    (cd vendor/leaner && verify_hashes "../../$src/kernel.sha256")
    if test "$profile" = scratch; then
        patch -s -f -F0 -d "$1/vendor/leaner" -p1 < "$src/growth.patch"
    else
        verify_hashes "$src/stack.sha256"
        while read -r sum file; do
            git apply --unidiff-zero --directory="$1/vendor/leaner" -p1 < "$file"
        done < "$src/stack.sha256"
        if test "$src" = agent; then
            pin=$PWD/$src/applied.sha256
            (cd "$1/vendor/leaner" && verify_hashes "$pin")
        fi
        if test "$profile" = stream || test "$profile" = admission; then
            verify_hashes bench/stream/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/stream/input.patch bench/stream/gather.patch
            cp bench/stream/read.blood "$1/src/"
            pin=$PWD/bench/stream/applied.sha256
            (cd "$1" && verify_hashes "$pin")
            if test "$profile" = admission; then
                verify_hashes bench/admission/input.sha256
                git apply --unidiff-zero --directory="$1" -p1 bench/admission/application.patch
                pin=$PWD/bench/admission/applied.sha256
                (cd "$1" && verify_hashes "$pin")
            fi
        fi
    fi
}
