include bench/stream/Makefile
.DEFAULT_GOAL := admission-report

AD := bench/admission
AO := .build/admission
AD_BASE := $(ST_DEPS) $(AD)/input.sha256 $(AD)/applied.sha256 $(AD)/application.patch
AD_BENCH := $(SG_BUILD) $(AD)/trial_profile.blood $(AD)/controls.patch $(AD)/controls.sha256 $(SG)/entry.blood $(SG)/measure.blood $(SG)/recheck.blood $(wildcard bench/arena/*.blood) $(RD)/compare.blood $(RD)/delta_ci.blood

.PHONY: admission admission-check admission-tools admission-kernel admission-pool admission-large admission-run admission-coverage
admission: $(AO)/blood-lean $(AO)/arena

$(AO)/blood-lean: $(AD_BASE) $(AG_DEPS)
	@sh agent/build.sh blood-lean admission >&2

$(AO)/arena: $(AD_BASE) $(filter-out bench/arena/build.sh,$(ROUND_DEPS)) $(SG)/build.sh
	@sh $(SG)/build.sh arena admission >&2

$(AO)/binders: $(AD_BASE) $(wildcard bench/binders/*.blood) $(SG)/build.sh
	@sh $(SG)/build.sh binders admission >&2

$(AO)/lab-trial: $(AD_BASE) $(SG)/lab.sh $(RD)/Golden.ndjson.gz
	@sh $(SG)/lab.sh trial admission >&2

$(AO)/measure: $(AD_BENCH)
	@sh $(SG)/build.sh measure admission >&2

$(AO)/compare: $(AD_BASE) $(wildcard bench/arena/*.blood) $(ST)/stream_main.blood $(ST)/compare.blood agent/phase.blood $(AD)/compare.patch
	@set -eu; mkdir -p $(AO); tmp=$$(mktemp -d $(AO)/compare.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	cp bench/arena/*.blood agent/phase.blood $(ST)/stream_main.blood $(ST)/compare.blood "$$tmp/src/"; \
	git apply --unidiff-zero --directory="$$tmp" -p1 $(AD)/compare.patch; \
	kit=$$PWD/$(BLOOD); (cd "$$tmp" && "$$kit" build blood_lean.stream.main --release --opt 1 --offline -o bin >&2); mv "$$tmp/bin" $@

$(AO)/watch: $(AD_BASE) $(AD)/watch.patch $(AD)/watch.sh $(AD)/watch.blood $(AD)/history.blood $(AD)/entry.blood bench/locality/common.blood
	@sh $(AD)/watch.sh >&2

admission-tools: $(AO)/blood-lean $(BIN)
	@sh agent/test.sh admission

admission-check: $(AO)/arena $(AO)/binders $(LAB) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@sh $(SG)/check.sh admission

admission-large: $(AO)/arena replay-inputs
	@sh $(SG)/extra.sh admission

admission-kernel: $(SB)/lab-trial $(SO)/lab-trial $(AO)/lab-trial $(AO)/measure $(REF)
	@$(AO)/measure kernel

admission-pool: $(AO)/measure
	@$(AO)/measure kernel pool $(AD)/kernel.json "$${FILE:-$(AD)/repeat.json}" "$${KEY:-total}"

admission-run: $(SO)/arena $(AO)/arena $(AO)/compare
	@set -eu; file="$${FILE:-}"; if test -z "$$file"; then \
	tmp=$$(mktemp -d $(AO)/input.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	sh bench/arena/replay-input.sh mathlib "$$tmp" >&2; file="$$tmp/good/mathlib.ndjson"; fi; \
	$(AO)/compare run "$$file"

admission-coverage: $(AO)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(AO)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(AO)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(AO)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(AO)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(AO)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

.PHONY: admission-report admission-node admission-history admission-proof admission-public admission-replay verify-admission
admission-report: $(AO)/measure $(AO)/compare
	@sh $(AD)/report.sh "$${KEY:-all}"

admission-node:
	@case "$${KEY:-root}" in root) jq -ce '.nodes.root' $(AD)/graph.json ;; \
	graph/*) jq -ce --arg key "$${KEY#graph/}" '.nodes[$$key]' $(AD)/graph.json ;; \
	history/*) jq -ce --arg key "$${KEY#history/}" --slurpfile plans bench/locality/plans.json -f $(AD)/history.jq $(AD)/history.json ;; \
	linux) $(MAKE) -s -f $(AD)/Makefile round-resubmission KEY="" ;; \
	linux/*) $(MAKE) -s -f $(AD)/Makefile round-resubmission KEY="$${KEY#*/}" ;; \
	focus/cost) $(MAKE) -s -f $(AD)/Makefile round-focus-cost KEY=instructions ;; \
	focus/*) $(MAKE) -s -f $(AD)/Makefile round-focus KEY="$${KEY#*/}" ;; \
	ci/*|extras/*) $(MAKE) -s -f $(AD)/Makefile admission-table FILE="$(AD)/$${KEY%%/*}.json" KEY="$${KEY#*/}" ;; \
	wtn|process|cache|mathlib|direct|checks|context|all) $(MAKE) -s -f $(AD)/Makefile admission-report KEY="$$KEY" ;; \
	*) exit 2 ;; esac

admission-history: $(AO)/watch
	@$(AO)/watch "$${KEY:-golden}"

admission-proof:
	@lean -DwarningAsError=true $(AD)/Policy.lean

admission-public admission-replay: $(AO)/watch $(GOLD) $(SURFACE) $(STEPS)
	@set -eu; tmp=$$(mktemp -d $(AO)/replay.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	for k in golden surface step-tests $(if $(filter admission-replay,$@),Chain Budget); do \
	$(AO)/watch "$$k" > "$$tmp/observed"; jq -c --arg k "$$k" '.[]|select(.module==$$k)' $(AD)/history.json > "$$tmp/want"; \
	cmp "$$tmp/observed" "$$tmp/want"; done

verify-admission: admission-proof admission-public $(AO)/measure $(AO)/compare
	@sh $(AD)/verify.sh

.PHONY: admission-extras admission-ci admission-table admission-entry admission-results
admission-results: admission-proof admission-replay admission-coverage $(AO)/blood-lean $(AO)/arena-696 $(AO)/arena $(AO)/measure $(AO)/binders $(LAB) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@sh $(AD)/checks.sh

$(AO)/arena-696: $(AD)/baseline.sh $(KERNEL) $(BLOOD)
	@sh $(AD)/baseline.sh >&2

admission-ci: $(AO)/arena-696 $(AO)/arena $(AO)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(AO)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(AO)/measure run ci "$$tmp"

admission-extras: $(AO)/arena-696 $(AO)/arena $(AO)/measure replay-inputs
	@set -eu; tmp=$$(mktemp -d $(AO)/extra.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(AO)/measure run extras "$$tmp"

admission-table: $(AO)/measure
	@$(AO)/measure table "$${FILE:-$(AD)/extras.json}" "$${KEY:-all}"

admission-entry:
	@sh bench/arena/entry.sh pgo

.PHONY: admission-focus
admission-focus: $(AO)/arena $(RB)/compare $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(AO)/focus.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	$(RB)/compare pr-focus "$${FROM_PR:-696@e642869f50d8}" "$${PR:-696}" "$${FILE:-$(RD)/resubmit.json}" "$${KEY:-instructions}" "$${PERCENT:-90}" "$$tmp"
