include bench/admission/Makefile
.DEFAULT_GOAL := quotient-node

QD := bench/quotient
QO := .build/quotient
Q_BASE := $(AD_BASE) $(QD)/input.sha256 $(QD)/applied.sha256 $(QD)/table.patch
Q_BENCH := $(SG_BUILD) $(AD)/controls.patch $(QD)/trial_profile.blood $(QD)/controls.patch $(QD)/controls.sha256 $(SG)/entry.blood $(SG)/measure.blood $(SG)/recheck.blood $(wildcard bench/arena/*.blood) $(RD)/compare.blood $(RD)/delta_ci.blood

.PHONY: quotient quotient-coverage quotient-proof quotient-check quotient-ci quotient-extras quotient-kernel quotient-tools quotient-test quotient-results quotient-node verify-quotient
quotient: $(QO)/blood-lean $(QO)/arena

$(QO)/blood-lean: $(Q_BASE) $(AG_DEPS)
	@sh agent/build.sh blood-lean quotient >&2

$(QO)/arena: $(Q_BASE) $(filter-out bench/arena/build.sh,$(ROUND_DEPS)) $(SG)/build.sh
	@sh $(SG)/build.sh arena quotient >&2

$(QO)/binders: $(Q_BASE) $(wildcard bench/binders/*.blood) $(SG)/build.sh
	@sh $(SG)/build.sh binders quotient >&2

$(QO)/lab-trial: $(Q_BASE) $(SG)/lab.sh $(RD)/Golden.ndjson.gz
	@sh $(SG)/lab.sh trial quotient >&2

$(QO)/measure: $(Q_BENCH)
	@sh $(SG)/build.sh measure quotient >&2

$(QO)/audit: $(Q_BASE) $(SG)/build.sh $(QD)/test.blood $(QD)/collisions.blood $(SG)/audit.blood
	@sh $(SG)/build.sh audit quotient >&2

quotient-proof:
	@lean -DwarningAsError=true $(QD)/Slot.lean

quotient-test: $(QO)/audit quotient-proof
	@$(QO)/audit

quotient-tools: $(QO)/blood-lean $(BIN)
	@sh agent/test.sh quotient

quotient-check: $(QO)/arena $(QO)/binders $(LAB) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@sh $(SG)/check.sh quotient

quotient-coverage: $(QO)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(QO)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(QO)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(QO)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(QO)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(QO)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

quotient-kernel: $(SB)/lab-trial $(AO)/lab-trial $(QO)/lab-trial $(QO)/measure $(REF)
	@$(QO)/measure kernel

quotient-ci: $(AO)/arena $(QO)/arena $(QO)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(QO)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(QO)/measure run ci "$$tmp"

quotient-extras: $(AO)/arena $(QO)/arena $(QO)/measure replay-inputs
	@set -eu; tmp=$$(mktemp -d $(QO)/extra.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(QO)/measure run extras "$$tmp"

.PHONY: quotient-public quotient-work quotient-certify quotient-live
$(QO)/watch: $(Q_BASE) $(QD)/watch.sh $(QD)/watch.patch $(QD)/work.blood $(QD)/watch.blood $(AD)/entry.blood bench/locality/common.blood
	@sh $(QD)/watch.sh >&2

quotient-work: $(QO)/watch
	@$(QO)/watch "$${KEY:-golden}"

quotient-public quotient-live: $(QO)/watch $(GOLD) $(SURFACE) $(STEPS)
	@set -eu; tmp=$$(mktemp -d $(QO)/replay.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	for k in golden surface step-tests $(if $(filter quotient-live,$@),Chain Budget); do \
	$(QO)/watch "$$k" > "$$tmp/observed"; jq -c --arg k "$$k" '.[]|select(.module==$$k)' $(QD)/work.json > "$$tmp/want"; \
	cmp "$$tmp/observed" "$$tmp/want"; done

quotient-results: quotient-live quotient-coverage quotient-test quotient-check quotient-tools

quotient-certify: quotient-coverage quotient-proof $(QO)/audit $(QO)/measure $(QO)/arena $(AO)/arena $(QO)/blood-lean $(QO)/binders $(LAB) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@$(QO)/audit | cmp - $(QD)/audit.json
	@sh $(QD)/checks.sh "$(or $(SCOPE),extras)"

quotient-node: $(QO)/measure
	@case "$${KEY:-root}" in root) jq -ce '.nodes.root' $(QD)/graph.json ;; \
	work/*) jq -ce --arg key "$${KEY#work/}" '.[]|select(.module==$$key)' $(QD)/work.json ;; \
	graph/*) jq -ce --arg key "$${KEY#graph/}" '.nodes[$$key]' $(QD)/graph.json ;; \
	kernel/*) $(QO)/measure kernel pool $(QD)/kernel.json $(QD)/repeat.json "$${KEY#kernel/}" ;; \
	ci/*|extras/*) $(QO)/measure table "$(QD)/$${KEY%%/*}.json" "$${KEY#*/}" ;; \
	wtn|budget|process|ci|extras|mathlib|checks|context|work|rebuild|all) sh $(QD)/report.sh "$$KEY" ;; \
	*) exit 2 ;; esac

verify-quotient: $(QO)/measure quotient-public quotient-proof $(QO)/audit
	@sh $(QD)/verify.sh
