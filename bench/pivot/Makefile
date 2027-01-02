include bench/relay/Makefile
.DEFAULT_GOAL := pivot
PV := bench/pivot
PV_BIN := .build/pivot
PV_BASE := $(RL_BASE) $(PV)/input.sha256 $(PV)/applied.sha256 $(PV)/cases.patch $(PV)/pivot.blood $(SG)/build.sh
PV_AGENT := $(RL_AGENT) $(PV)/graph.patch $(PV)/pages.sha256 $(PV)/pages.blood
.PHONY: pivot pivot-smoke pivot-proof pivot-coverage pivot-check pivot-audit pivot-pages pivot-dist verify-pivot
pivot: $(PV_BIN)/arena $(PV_BIN)/lab-trial $(PV_BIN)/blood-lean

$(PV_BIN)/arena: $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(PV_BIN)/shadow: $(AP)/audit.patch $(wildcard $(AP)/audit_*.blood)
$(PV_BIN)/binders: $(wildcard bench/binders/*.blood)
$(PV_BIN)/arena $(PV_BIN)/shadow $(PV_BIN)/binders $(PV_BIN)/smoke: $(PV_BASE)
	@sh $(SG)/build.sh $(@F) pivot >&2

$(PV_BIN)/measure: $(RX_BENCH) $(PV)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure pivot >&2

$(PV_BIN)/lab-trial: $(PV_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh pivot >&2

$(PV_BIN)/blood-lean: $(PV_BASE) $(PV_AGENT)
	@sh agent/build.sh blood-lean pivot >&2

pivot-smoke: $(PV_BIN)/smoke $(RD)/Golden.ndjson.gz $(PV)/golden.json
	@set -eu; tmp=$$(mktemp -d $(PV_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(PV_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; cmp "$$tmp/result" $(PV)/golden.json
	@bash $(AP)/controls.sh smoke pivot
	@bash $(RT)/test.sh smoke pivot | cmp - $(RT)/test.json
	@bash $(RL)/test.sh smoke pivot | cmp - $(RL)/test.json
	@bash $(PV)/test.sh smoke | cmp - $(PV)/test.json
	@bash $(PV)/equality.sh smoke | cmp - $(PV)/equality.json

pivot-proof:
	@lean -DwarningAsError=true $(PV)/Pivot.lean

pivot-audit: $(PV_BIN)/lab-trial .build/arena-2027-01-01/sha256
	@bash $(RL)/audit.sh pivot | cmp - $(PV)/audit.json

pivot-coverage: $(PV_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(PV_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(PV_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(PV_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(PV_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(PV_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

pivot-check: pivot pivot-proof pivot-audit $(PV_BIN)/smoke $(PV_BIN)/shadow $(PV_BIN)/binders $(BIN) $(LAB) $(EXPORT) $(REF)
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash bench/lens/wire.sh $(PV_BIN)/blood-lean | cmp - bench/lens/wire.json
	@bash $(RT)/test.sh full pivot | cmp - $(RT)/test.json
	@bash $(RL)/test.sh full pivot | cmp - $(RL)/test.json
	@bash $(PV)/test.sh full | cmp - $(PV)/test.json
	@bash $(PV)/equality.sh full | cmp - $(PV)/equality.json
	@bash $(AP)/audit.sh pivot | cmp - $(AP)/audit.json
	@bash $(AP)/controls.sh full pivot | cmp - $(PV)/controls.json
	@bash $(RX)/pipe.sh pivot
	@bash $(BU)/boundary.sh pivot
	@bash $(BU)/transport.sh pivot | cmp - $(PV)/transport.json
	@sh $(SG)/check.sh pivot

pivot-pages: $(PV_BIN)/blood-lean $(PV_BIN)/measure $(RB)/compare
	@bash $(PIPE)/verify-pages.sh pivot | cmp - $(PV)/wire.json

verify-pivot: pivot-proof pivot-smoke pivot-pages verify-pivot-linux
	@bash $(RT)/verify.sh verify pivot
	@sh $(FD)/verify-mathlib.sh pivot
	@bash $(RL)/library.sh pivot | cmp - $(PV)/library.json
	@cd $(PV) && shasum -a 256 -c -s sha256

pivot-dist: $(PV_BIN)/arena verify-pivot
	@sh $(RT)/dist.sh pivot

.PHONY: pivot-ci pivot-kernel pivot-mathlib pivot-stream
pivot-ci: $(RL_BIN)/arena $(PV_BIN)/arena $(PV_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(PV_BIN)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(PV_BIN)/measure run ci "$$tmp"

pivot-kernel: $(SB)/lab-trial $(RL_BIN)/lab-trial $(PV_BIN)/lab-trial $(PV_BIN)/measure $(REF)
	@$(PV_BIN)/measure kernel

pivot-mathlib: $(RB)/compare $(RL_BIN)/arena $(PV_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial pivot

pivot-stream: $(PV_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh pivot

.PHONY: pivot-weights pivot-trace
$(PV_BIN)/weights: $(PV_BASE) $(RL)/weigh.blood $(RL)/weigh_main.blood $(RL)/weights.blood $(RL)/weights.patch $(RL)/weights.sh
	@bash $(RL)/weights.sh --build pivot

pivot-weights: $(PV_BIN)/weights
	@bash $(RL)/weights.sh "" pivot | cmp - $(PV)/weights.json
	@cat $(PV)/weights.json

pivot-trace: $(PV_BIN)/lab-trial
	@bash $(RL)/trace.sh pivot

.PHONY: pivot-linux pivot-fetch pivot-peers verify-pivot-linux
pivot-linux: $(RB)/compare
	@sh $(RX)/node.sh pivot table

pivot-fetch: $(RB)/compare
	@bash $(RL)/collect.sh --fetch pivot
	@bash $(RL)/job.sh --fetch pivot

pivot-peers: $(RB)/compare
	@cat $(PV)/peers.tsv

verify-pivot-linux: $(RB)/compare
	@sh $(RX)/linux.sh pivot
	@bash $(RL)/check.sh pivot
	@set -eu; profile=pivot; . $(RX)/pins.sh; \
	"$$tool" pr-omit "$$first" "$$second" "$$d/linux.json" | cmp - "$$d/omission.json"; \
	jq -es -f "$$d/omission.jq" "$$d/linux.json" "$$d/omission.json" >/dev/null
