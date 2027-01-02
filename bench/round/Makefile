include bench/arena/Makefile

RD := bench/round
RB := .build/round
ROUND_DEPS := $(SOURCES) $(KERNEL) $(BLOOD) bench/arena/build.sh $(RD)/profile.sh $(RD)/Golden.ndjson.gz

$(RB)/arena-695: $(ROUND_DEPS)
	@sh $(RD)/profile.sh "$$PWD/$(BLOOD)" "$$(xcrun --find llvm-profdata)" arena-695 >&2

$(RB)/compare: $(ROUND_DEPS) $(RD)/Makefile $(wildcard $(RD)/*.blood) $(wildcard bench/arena/*.blood)
	@set -eu; mkdir -p $(RB); root=$$PWD; tmp=$$(mktemp -d $(RB)/compare.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	cp bench/arena/*.blood $(RD)/*.blood "$$tmp/src/"; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build blood_lean.round.main --release --opt 1 --offline -o compare) >&2; \
	mv "$$tmp/compare" "$@"

.PHONY: round-compare round-table round-fixture verify-round
round-compare: $(RB)/arena-695 $(RB)/compare
	@sh $(RD)/compare.sh

round-table: $(RB)/compare
	@$(RB)/compare table "$${FILE:-$(RD)/samples.json}"

round-fixture: $(GOLD)
	@gzip -dc $(RD)/Golden.ndjson.gz | cmp - .build/golden/kernel.ndjson
	@printf '%s  %s\n' "$$(jq -er .source_sha256 $(RD)/training.json)" tests/Golden.lean | shasum -a 256 -c -s

verify-round: $(RB)/compare
	@set -eu; tmp=$$(mktemp -d $(RB)/tests.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(RB)/compare table $(RD)/samples.json > "$$tmp/rows"; cmp "$$tmp/rows" $(RD)/metrics.tsv; \
	for mutation in '.[0].native.wall_ns+=1' '.[1].trained.samples.exit[1]=1' '.[0].sha256=.[1].sha256' '.[0].trained.sha256=.[0].native.sha256' '.[2].trained.footprints=[]' '.[3]=.[0]' '.[0].retired_ratio=1'; do \
	    jq -c "$$mutation" $(RD)/samples.json > "$$tmp/bad"; \
	    rc=0; $(RB)/compare table "$$tmp/bad" > "$$tmp/out" 2> "$$tmp/err" || rc=$$?; \
	    test "$$rc" = 1; test ! -s "$$tmp/out"; grep -Eq '^(profile_|round_)' "$$tmp/err"; \
	done; \
	(cd $(RD) && shasum -a 256 -c -s sha256)

.PHONY: round-ci round-ci-table verify-round-ci round-pr round-pr-peers round-pr-table round-pr-cpu
export FROM_PR PERCENT
.PHONY: round-focus round-focus-cost round-resubmission verify-round-focus
round-resubmission: $(RB)/compare
	@$(RB)/compare pr-table 696@e642869f50d8 696 "$${FILE:-$(RD)/resubmit.json}" "$${KEY:-}"

verify-round-focus: $(RB)/compare
	@lean -DwarningAsError=true $(RD)/Minimum.lean
	@lean -DwarningAsError=true $(RD)/Peak.lean
	@sh $(RD)/verify-focus.sh

round-focus round-focus-cost: $(RB)/compare
	@$(RB)/compare $(patsubst round-%,pr-%,$@) "$${FROM_PR:-696@e642869f50d8}" "$${PR:-696}" "$${FILE:-$(RD)/resubmit.json}" "$${KEY:-instructions}" "$${PERCENT:-90}"
.PHONY: round-pr-target round-pr-labels
round-ci round-pr round-pr-peers round-pr-cpu round-pr-target round-pr-labels: $(RB)/compare
	@sh $(RD)/ci.sh "$@"

round-pr-table: $(RB)/compare
	@$(RB)/compare pr-table "$${FROM_PR:-695}" "$${PR:-696}" "$${FILE:-$(RD)/pr.json}" "$${KEY:-}"

round-ci-table: $(RB)/compare
	@$(RB)/compare ci-table "$${FILE:-$(RD)/ci.json}"

verify-round-ci: $(RB)/compare
	@set -eu; tmp=$$(mktemp -d $(RB)/results.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(RB)/compare ci-table $(RD)/ci.json > "$$tmp/rows"; cmp "$$tmp/rows" $(RD)/ci.tsv; \
	for mutation in '.mathlib=true' '.wins+=1' '.new_instructions+=1' '.cases[1]=.cases[0]' '.correct[1]=9999' \
	        '.cases[0].before=0' '.runs[0]=.runs[1]' '.cases[0].name="mathlib"' '.cases[0].new_ns+=1'; do \
	    jq -c "$$mutation" $(RD)/ci.json > "$$tmp/bad"; \
	    rc=0; $(RB)/compare ci-table "$$tmp/bad" > "$$tmp/out" 2> "$$tmp/err" || rc=$$?; \
	    test "$$rc" = 1; test ! -s "$$tmp/out"; grep -Eq '^ci_' "$$tmp/err"; \
	done

.PHONY: round-merged round-merged-table
round-merged: $(RB)/compare
	@sh $(RD)/merged.sh

round-merged-table: $(RB)/compare
	@$(RB)/compare merged-table "$${FILE:-$(RD)/merged.json}"

.PHONY: round-merged-node round-merged-cpu verify-round-merged
export KEY
round-merged-node: $(RB)/compare
	@$(RB)/compare merged-node "$${FILE:-$(RD)/merged.json}" "$${KEY:-mathlib}"

round-merged-cpu: $(RB)/compare
	@sh $(RD)/merged.sh merged-cpu

verify-round-merged: $(RB)/compare
	@set -eu; tmp=$$(mktemp -d $(RB)/site.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(RB)/compare merged-table $(RD)/merged.json > "$$tmp/rows"; cmp "$$tmp/rows" $(RD)/merged.tsv; \
	$(RB)/compare merged-node $(RD)/merged.json mathlib > "$$tmp/math"; cmp "$$tmp/math" $(RD)/mathlib.tsv; \
	if test -f $(RB)/site-53167043392.json && test -f $(RB)/site-53213064416.json; then \
	    sh $(RD)/merged.sh > "$$tmp/replay"; cmp "$$tmp/replay" $(RD)/merged.json; \
	    sh $(RD)/merged.sh merged-cpu > "$$tmp/speeds"; cmp "$$tmp/speeds" $(RD)/cpu.tsv; \
	fi; \
	for mutation in '.mathlib=false' '.stage="pull_request"' '.same_input=59' '.runs[0]=.runs[1]' \
	        '.cases[0].new_ns+=1' '.cases[0].after=0' '.results_sha256[0]=.results_sha256[1]' \
	        '(.cases[]|select(.name=="mathlib")|.name)="other"' '.correct[0]=9999' '.new_peak_rss=1'; do \
	    jq -c "$$mutation" $(RD)/merged.json > "$$tmp/bad"; \
	    rc=0; $(RB)/compare merged-table "$$tmp/bad" > "$$tmp/out" 2> "$$tmp/err" || rc=$$?; \
	    test "$$rc" = 1; test ! -s "$$tmp/out"; grep -Eq '^ci_' "$$tmp/err"; \
	done

.PHONY: round-live
round-live: $(RB)/compare
	@set -eu; tmp=$$(mktemp -d $(RB)/live.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if test -z "$${FILE:-}"; then \
		FILE="$$tmp/results.json"; \
		curl -qfsSL --retry 2 --max-time 90 --max-filesize 67108864 'https://arena.lean-lang.org/results.json' -o "$$FILE"; \
	fi; $(RB)/compare pr-live "$${PR:-696@d200046e34b2}" "$$FILE"

.PHONY: verify-round-pr
verify-round-pr: $(RB)/compare verify-round-focus
	@set -eu; tmp=$$(mktemp -d $(RB)/pr.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	tool=$(RB)/compare; \
	$$tool pr-table 695 696 $(RD)/pr.json "" > "$$tmp/table"; cmp "$$tmp/table" $(RD)/pr.tsv; \
	awk -F '\t' 'NR==1 {next} $$1!=696 || checker[$$2]++ || NF!=17 || $$17=="" || $$9>$$10 {exit 1} \
		$$9<$$10 && ($$11!="" || $$12!="" || $$13!="" || $$14!="" || $$15!="" || $$16!="") {exit 1} \
		$$9==$$10 && ($$11<=0 || $$12<=0 || $$13=="" || $$14=="" || $$15<=0 || $$16=="") {exit 1} \
		$$2=="blood-lean" {ours++; if ($$13!=1 || $$14!=1 || $$16!=1) exit 1} END {if (ours!=1) exit 1}' $(RD)/pr-peers.tsv; \
	awk -F '\t' 'NR==FNR {if ($$1==696) {n=$$5; ticks=$$6; wall=$$7; rss=$$8} next} \
		$$2=="blood-lean" && ($$9!=n || $$11!=ticks || $$15!=wall || $$12!=rss) {exit 1}' $(RD)/pr.tsv $(RD)/pr-peers.tsv; \
	old=$(RB)/pr-$$($$tool pr-run 695).json; new=$(RB)/pr-$$($$tool pr-run 696).json; \
	if test -f "$$old" && test -f "$$new"; then \
		$$tool pr 695 696 "$$old" "$$new" > "$$tmp/replay"; cmp "$$tmp/replay" $(RD)/pr.json; \
		$$tool pr-cpu 695 696 "$$old" "$$new" > "$$tmp/clock"; cmp "$$tmp/clock" $(RD)/pr-cpu.tsv; \
		$$tool pr-peers 696 "$$new" > "$$tmp/rivals"; cmp "$$tmp/rivals" $(RD)/pr-peers.tsv; \
		if $$tool pr 695 696 "$$new" "$$old" > "$$tmp/no" 2> "$$tmp/err"; then exit 1; fi; \
		test ! -s "$$tmp/no"; grep -qx ci_run "$$tmp/err"; \
	fi; \
	if test -f $(RB)/site-53213064416.json; then \
		$$tool pr-live 695 $(RB)/site-53213064416.json > "$$tmp/live"; \
		jq -e '.rank==7 and .status=="accepted" and .score_x>1 and .wall_x<1 and .rss_ratio<1' "$$tmp/live" >/dev/null; \
		$$tool pr-live 696 $(RB)/site-53213064416.json > "$$tmp/prior"; \
		jq -e '.status=="unlisted" and .rank==null and .score_x==null and .wall_x==null' "$$tmp/prior" >/dev/null; \
	fi; \
	for change in '.candidate=.baseline' '.stage="push"' '.mathlib=true' '.runs[0]=.runs[1]' \
	    '.results_sha256[0]=.results_sha256[1]' '.wins+=1' '.cases[0].after=0' '.cases[1].name="mathlib"' \
	    '.cases[0].old_ns+=1' '.cases[0].new_rss=0' '.correct[1]=9999'; do \
		jq -c "$$change" $(RD)/pr.json > "$$tmp/bad"; \
		if $$tool pr-table 695 696 "$$tmp/bad" "" > "$$tmp/no" 2> "$$tmp/err"; then exit 1; fi; \
		test ! -s "$$tmp/no"; grep -q '^ci_' "$$tmp/err"; \
	done
