target_profile=$profile
case "$target_profile" in congruent|frontier|retention|bounded|scatter|span|horner) with_congruence=yes ;; *) with_congruence=no ;; esac
if test "$target_profile" = relay || test "$target_profile" = pivot || test "$target_profile" = witness || test "$target_profile" = trail || test "$target_profile" = compose || test "$target_profile" = prefilter || test "$target_profile" = fields || test "$target_profile" = reserve || test "$with_congruence" = yes; then profile=route; fi
case "$profile" in
    scratch|rows|agent|stream|admission|quotient|redex|fold|pipe|burst|nested|apart|route) ;;
    *) exit 2 ;;
esac
out=.build/$target_profile
src=bench/$profile
case "$profile" in agent|stream|admission|quotient|redex|fold|pipe|burst|nested|apart|route) src=agent ;; esac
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
        if test "$src" != agent; then return 0; fi
        pin=$PWD/$src/applied.sha256
        (cd "$1/vendor/leaner" && verify_hashes "$pin")
        if test "$profile" = agent; then return 0; fi
        verify_hashes bench/stream/input.sha256
        git apply --unidiff-zero --directory="$1" -p1 bench/stream/input.patch bench/stream/gather.patch
        cp bench/stream/read.blood "$1/src/"
        pin=$PWD/bench/stream/applied.sha256
        (cd "$1" && verify_hashes "$pin")
        if test "$profile" = stream; then return 0; fi
        verify_hashes bench/admission/input.sha256
        git apply --unidiff-zero --directory="$1" -p1 bench/admission/application.patch
        pin=$PWD/bench/admission/applied.sha256
        (cd "$1" && verify_hashes "$pin")
        if test "$profile" = admission; then return 0; fi
        layer=$profile
        case "$profile" in
            quotient) change=table.patch ;;
            redex|fold|pipe|burst|nested|apart|route) layer=redex; change=contract.patch ;;
            *) return 2 ;;
        esac
        verify_hashes "bench/$layer/input.sha256"
        git apply --unidiff-zero --directory="$1" -p1 "bench/$layer/$change"
        pin=$PWD/bench/$layer/applied.sha256
        (cd "$1" && verify_hashes "$pin")
        if test "$profile" = fold || test "$profile" = pipe || test "$profile" = burst || test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then
            verify_hashes bench/fold/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/fold/congruence.patch
            cp bench/fold/fold.blood "$1/vendor/leaner/src/"
            pin=$PWD/bench/fold/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$profile" = pipe || test "$profile" = burst || test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then
            verify_hashes bench/pipe/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/pipe/stat.patch
            cp bench/pipe/size.blood "$1/src/"
            pin=$PWD/bench/pipe/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$profile" = burst || test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then
            verify_hashes bench/burst/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/burst/batch.patch
            cp bench/burst/fill.blood "$1/src/"
            pin=$PWD/bench/burst/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$profile" = nested || test "$profile" = apart || test "$profile" = route; then
            verify_hashes bench/nested/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/nested/cases.patch
            cp bench/nested/nested.blood "$1/vendor/leaner/src/"
            pin=$PWD/bench/nested/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$profile" = apart || test "$profile" = route; then
            verify_hashes bench/apart/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/apart/verdict.patch
            cp bench/apart/apart.blood "$1/vendor/leaner/src/"
            pin=$PWD/bench/apart/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$profile" = route; then
            verify_hashes bench/route/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/route/cases.patch
            cp bench/route/demand.blood bench/route/fields.blood bench/route/route.blood "$1/vendor/leaner/src/"
            pin=$PWD/bench/route/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = relay || test "$target_profile" = pivot || test "$target_profile" = witness || test "$target_profile" = trail || test "$target_profile" = compose || test "$target_profile" = prefilter || test "$target_profile" = fields || test "$target_profile" = reserve || test "$with_congruence" = yes; then
            verify_hashes bench/relay/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/relay/cases.patch
            cp bench/relay/relay.blood "$1/vendor/leaner/src/"
            pin=$PWD/bench/relay/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = pivot || test "$target_profile" = witness || test "$target_profile" = trail || test "$target_profile" = compose || test "$target_profile" = prefilter || test "$target_profile" = fields || test "$target_profile" = reserve || test "$with_congruence" = yes; then
            verify_hashes bench/pivot/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/pivot/cases.patch
            cp bench/pivot/pivot.blood "$1/vendor/leaner/src/"
            pin=$PWD/bench/pivot/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = witness || test "$target_profile" = trail || test "$target_profile" = compose || test "$target_profile" = prefilter || test "$target_profile" = fields || test "$target_profile" = reserve || test "$with_congruence" = yes; then
            verify_hashes bench/witness/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/witness/cases.patch
            cp bench/witness/witness.blood "$1/vendor/leaner/src/"
            pin=$PWD/bench/witness/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = trail || test "$target_profile" = compose || test "$target_profile" = prefilter || test "$target_profile" = fields || test "$target_profile" = reserve || test "$with_congruence" = yes; then
            verify_hashes bench/trail/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/trail/cases.patch
            cp bench/trail/trail.blood "$1/vendor/leaner/src/"
            pin=$PWD/bench/trail/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = compose || test "$target_profile" = prefilter || test "$target_profile" = fields || test "$target_profile" = reserve || test "$with_congruence" = yes; then
            verify_hashes bench/compose/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/compose/cases.patch
            cp bench/compose/compose.blood "$1/vendor/leaner/src/"
            pin=$PWD/bench/compose/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = fields || test "$target_profile" = reserve || test "$with_congruence" = yes; then
            verify_hashes bench/fields/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/fields/cases.patch
            cp bench/fields/selection.blood "$1/vendor/leaner/src/"
            pin=$PWD/bench/fields/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$with_congruence" = yes; then
            verify_hashes bench/congruent/input.sha256
            git apply --directory="$1" -p1 bench/congruent/congruence.patch
            cp bench/congruent/judgment.blood "$1/vendor/leaner/src/"
            pin=$PWD/bench/congruent/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = frontier || test "$target_profile" = retention || test "$target_profile" = bounded || test "$target_profile" = scatter || test "$target_profile" = span || test "$target_profile" = horner; then
            verify_hashes bench/frontier/input.sha256
            git apply --directory="$1" -p1 bench/frontier/resume.patch
            pin=$PWD/bench/frontier/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = bounded || test "$target_profile" = scatter || test "$target_profile" = span || test "$target_profile" = horner; then
            verify_hashes bench/bounded/input.sha256
            git apply --directory="$1" -p1 bench/bounded/probe.patch
            pin=$PWD/bench/bounded/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = horner; then
            verify_hashes bench/horner/input.sha256
            git apply --directory="$1" -p1 bench/horner/spine.patch
            pin=$PWD/bench/horner/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = span; then
            verify_hashes bench/span/input.sha256
            git apply --directory="$1" -p1 bench/span/copy.patch
            pin=$PWD/bench/span/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = scatter; then
            verify_hashes bench/scatter/input.sha256
            git apply --directory="$1" -p1 bench/scatter/slot.patch
            pin=$PWD/bench/scatter/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = retention; then
            verify_hashes bench/retention/input.sha256
            git apply --directory="$1" -p1 bench/retention/split.patch
            pin=$PWD/bench/retention/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = reserve; then
            verify_hashes bench/reserve/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/reserve/cap.patch
            pin=$PWD/bench/reserve/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
        if test "$target_profile" = prefilter; then
            verify_hashes bench/prefilter/input.sha256
            git apply --unidiff-zero --directory="$1" -p1 bench/prefilter/arms.patch
            pin=$PWD/bench/prefilter/applied.sha256
            (cd "$1" && verify_hashes "$pin")
        fi
    fi
}
