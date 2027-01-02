include bench/admission/Makefile
.DEFAULT_GOAL := redex-node

RX := bench/redex
RX_BIN := .build/redex
RX_BASE := $(AD_BASE) $(RX)/input.sha256 $(RX)/applied.sha256 $(RX)/contract.patch
RX_BENCH := $(SG_BUILD) $(AD)/controls.patch bench/quotient/trial_profile.blood bench/quotient/controls.patch $(RX)/controls.sha256 $(SG)/entry.blood $(SG)/measure.blood $(SG)/recheck.blood $(wildcard bench/arena/*.blood) $(RD)/compare.blood $(RD)/delta_ci.blood

.PHONY: redex redex-entry redex-certify redex-coverage redex-proof redex-check redex-ci redex-stream redex-kernel redex-tools redex-test redex-results redex-node verify-redex
redex: $(RX_BIN)/blood-lean $(RX_BIN)/arena

$(RX_BIN)/blood-lean: $(RX_BASE) $(AG_DEPS)
	@sh agent/build.sh blood-lean redex >&2

$(RX_BIN)/arena: $(RX_BASE) $(filter-out bench/arena/build.sh,$(ROUND_DEPS)) $(SG)/build.sh
	@sh $(SG)/build.sh arena redex >&2

$(RX_BIN)/binders: $(RX_BASE) $(wildcard bench/binders/*.blood) $(SG)/build.sh
	@sh $(SG)/build.sh binders redex >&2

$(RX_BIN)/lab-trial: $(RX_BASE) $(SG)/lab.sh $(RD)/Golden.ndjson.gz
	@sh $(SG)/lab.sh trial redex >&2

$(RX_BIN)/measure: $(RX_BENCH)
	@sh $(SG)/build.sh measure redex >&2

$(RX_BIN)/audit: $(RX_BASE) $(SG)/build.sh $(RX)/test.blood $(RX)/collisions.blood $(SG)/audit.blood
	@sh $(SG)/build.sh audit redex >&2

redex-proof:
	@lean -DwarningAsError=true $(RX)/Spine.lean

redex-test: $(RX_BIN)/audit redex-proof
	@$(RX_BIN)/audit

redex-tools: $(RX_BIN)/blood-lean $(BIN)
	@sh agent/test.sh redex

redex-check: $(RX_BIN)/arena $(RX_BIN)/binders $(LAB) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(RX)/pipe.sh
	@sh $(SG)/check.sh redex

redex-coverage: $(RX_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(RX_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(RX_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(RX_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(RX_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(RX_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

redex-kernel: $(SB)/lab-trial $(AO)/lab-trial $(RX_BIN)/lab-trial $(RX_BIN)/measure $(REF)
	@$(RX_BIN)/measure kernel

redex-ci: $(AO)/arena $(RX_BIN)/arena $(RX_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(RX_BIN)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(RX_BIN)/measure run ci "$$tmp"

redex-stream: $(RX_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh

redex-results: redex-coverage redex-test redex-tools redex-check

redex-entry:
	@sh bench/arena/entry.sh pgo

redex-certify: redex-coverage redex-proof $(RX_BIN)/audit $(RX_BIN)/arena $(RX_BIN)/binders $(RX_BIN)/blood-lean $(LAB) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(RX)/pipe.sh
	@sh $(RX)/checks.sh

RX_NEW := 696@cde720ff0cf2
.PHONY: redex-linux redex-history redex-local verify-redex-linux
redex-linux: $(RB)/compare
	@$(RB)/compare pr-table 696 $(RX_NEW) "$(RX)/linux.json" "$${KEY:-}"

redex-history: $(RB)/compare
	@sh $(RX)/linux.sh --fetch

verify-redex-linux: $(RB)/compare verify-round-focus
	@sh $(RX)/linux.sh

redex-local: $(RX_BIN)/arena $(RB)/compare $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(RX_BIN)/focus.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	$(RB)/compare pr-focus 696 $(RX_NEW) $(RX)/linux.json "$${KEY:-instructions}" "$${PERCENT:-90}" "$$tmp"

RX_AGENT := $(filter history linux linux/% focus/% cost/%,$(KEY))
RX_MEASURE := $(filter-out root graph/% competitors peer/% limit/% cpu labels,$(KEY))
redex-node: $(if $(RX_AGENT),$(RB)/compare,$(if $(RX_MEASURE),$(RX_BIN)/measure))
	@case "$${KEY:-root}" in root) jq -ce '.nodes.root' $(RX)/graph.json ;; \
	history) $(RB)/compare pr-history "$(RX)/linux.json" ;; \
	linux/accept|linux/reject|linux/all) $(RB)/compare pr-group 696 $(RX_NEW) "$(RX)/linux.json" "$${KEY#*/}" ;; \
	linux|linux/*) key=$${KEY#linux}; $(RB)/compare pr-table 696 $(RX_NEW) "$(RX)/linux.json" "$${key#/}" ;; \
	focus/*|cost/*) mode=pr-focus; if test "$${KEY%%/*}" = cost; then mode=pr-focus-cost; fi; \
	    $(RB)/compare "$$mode" 696 $(RX_NEW) "$(RX)/linux.json" "$${KEY#*/}" "$${PERCENT:-90}" ;; \
	limit/*) jq -ce --arg metric "$${KEY#limit/}" 'if $$metric=="wall_ns" or $$metric=="instructions" then del(.instructions,.wall_ns)+{($$metric):.[$$metric]} else error("metric") end' $(RX)/target.json ;; \
	competitors) cat $(RX)/peers.tsv ;; \
	peer/*) awk -F '\t' -v k="$${KEY#peer/}" 'NR==1{header=$$0} $$2==k && NR>1{print header;print;ok=1} END{if(!ok)exit 2}' $(RX)/peers.tsv ;; \
	labels) cat $(RX)/labels.json ;; \
	cpu) cat $(RX)/linux-cpu.tsv ;; \
	graph/*) jq -ce --arg key "$${KEY#graph/}" '.nodes[$$key]' $(RX)/graph.json ;; \
	kernel/*) $(RX_BIN)/measure kernel pool $(RX)/kernel.json $(RX)/repeat.json "$${KEY#kernel/}" ;; \
	ci/*) $(RX_BIN)/measure table "$(RX)/ci.json" "$${KEY#*/}" ;; \
	stream/*) jq -ce --arg key "$${KEY#stream/}" '.cases[]|select(.name==$$key)' $(RX)/stream.json ;; \
	wtn|process|phases|accepted|rejected|ci|checks|context|budget|stream|all) sh $(RX)/report.sh "$$KEY" ;; \
	*) exit 2 ;; esac

verify-redex: $(RX_BIN)/measure redex-proof $(RX_BIN)/audit
	@sh $(RX)/verify.sh
