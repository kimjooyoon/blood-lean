include bench/pivot/Makefile
.DEFAULT_GOAL := witness-build
WS := bench/witness
WS_BIN := .build/witness
WS_BASE := $(PV_BASE) $(WS)/input.sha256 $(WS)/applied.sha256 $(WS)/cases.patch $(WS)/witness.blood $(SG)/build.sh
WS_AGENT := $(PV_AGENT) $(WS)/graph.patch $(WS)/pages.sha256 $(WS)/pages.blood
.PHONY: witness-build witness-smoke witness-proof witness-coverage witness-check witness-audit witness-pages witness-dist verify-witness
witness-build: $(WS_BIN)/arena $(WS_BIN)/lab-trial $(WS_BIN)/blood-lean

$(WS_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(WS_BIN)/shadow: $(AP)/audit.patch $(wildcard $(AP)/audit_*.blood)
$(WS_BIN)/binders: $(wildcard bench/binders/*.blood)
$(WS_BIN)/arena $(WS_BIN)/shadow $(WS_BIN)/binders $(WS_BIN)/smoke: $(WS_BASE)
	@sh $(SG)/build.sh $(@F) witness >&2

$(WS_BIN)/measure: $(RX_BENCH) $(WS)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure witness >&2

$(WS_BIN)/lab-trial: $(WS_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh witness >&2

$(WS_BIN)/blood-lean: $(WS_BASE) $(WS_AGENT)
	@sh agent/build.sh blood-lean witness >&2

witness-smoke: $(WS_BIN)/smoke $(RD)/Golden.ndjson.gz $(WS)/golden.json
	@set -eu; tmp=$$(mktemp -d $(WS_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(WS_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; cmp "$$tmp/result" $(WS)/golden.json
	@bash $(AP)/controls.sh smoke witness
	@bash $(RT)/test.sh smoke witness | cmp - $(RT)/test.json
	@bash $(RL)/test.sh smoke witness | cmp - $(RL)/test.json
	@bash $(PV)/test.sh smoke witness | cmp - $(PV)/test.json
	@bash $(WS)/test.sh smoke | cmp - $(WS)/test.json
	@bash $(PV)/equality.sh smoke witness | cmp - $(PV)/equality.json

witness-proof: pivot-proof
	@lean -DwarningAsError=true $(WS)/Witness.lean

witness-audit: $(WS_BIN)/lab-trial .build/arena-2027-01-01/sha256
	@bash $(RL)/audit.sh witness | cmp - $(WS)/audit.json

witness-coverage: $(WS_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(WS_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(WS_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(WS_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(WS_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(WS_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

witness-check: witness-build witness-proof witness-audit $(WS_BIN)/smoke $(WS_BIN)/shadow $(WS_BIN)/binders $(BIN) $(LAB) $(EXPORT) $(REF)
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash bench/lens/wire.sh $(WS_BIN)/blood-lean | cmp - bench/lens/wire.json
	@bash $(RT)/test.sh full witness | cmp - $(RT)/test.json
	@bash $(RL)/test.sh full witness | cmp - $(RL)/test.json
	@bash $(PV)/test.sh full witness | cmp - $(PV)/test.json
	@bash $(WS)/test.sh full | cmp - $(WS)/test.json
	@bash $(PV)/equality.sh full witness | cmp - $(PV)/equality.json
	@bash $(AP)/audit.sh witness | cmp - $(AP)/audit.json
	@bash $(AP)/controls.sh full witness | cmp - $(WS)/controls.json
	@bash $(RX)/pipe.sh witness
	@bash $(BU)/boundary.sh witness
	@bash $(BU)/transport.sh witness | cmp - $(WS)/transport.json
	@sh $(SG)/check.sh witness

witness-pages: $(WS_BIN)/blood-lean $(WS_BIN)/measure $(RB)/compare
	@bash $(PIPE)/verify-pages.sh witness | cmp - $(WS)/wire.json

verify-witness: verify-witness-phases witness-proof witness-smoke witness-pages verify-witness-linux
	@bash $(RT)/verify.sh verify witness
	@sh $(FD)/verify-mathlib.sh witness
	@bash $(RL)/library.sh witness | cmp - $(WS)/library.json
	@cd $(WS) && shasum -a 256 -c -s sha256

.PHONY: witness-repro
witness-repro: bootstrap
	@set -eu; want=$$(jq -er .candidate $(WS)/ci.json); \
	for n in 1 2; do \
	    sh $(SG)/build.sh arena witness >&2; \
	    printf '%s  %s\n' "$$want" $(WS_BIN)/arena | shasum -a 256 -c -s; \
	done; jq -cn --arg sha "$$want" '{builds:2,platform:"macos-arm64",matches_measured:true,sha256:$$sha}'

witness-dist: $(WS_BIN)/arena verify-witness
	@sh $(RT)/dist.sh witness

.PHONY: witness-ci witness-kernel witness-mathlib witness-stream
witness-ci: $(PV_BIN)/arena $(WS_BIN)/arena $(WS_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(WS_BIN)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(WS_BIN)/measure run ci "$$tmp"

witness-kernel: $(SB)/lab-trial $(PV_BIN)/lab-trial $(WS_BIN)/lab-trial $(WS_BIN)/measure $(REF)
	@$(WS_BIN)/measure kernel

witness-mathlib: $(RB)/compare $(PV_BIN)/arena $(WS_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial witness

witness-stream: $(WS_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh witness

.PHONY: witness-weights witness-trace
$(WS_BIN)/weights: $(WS_BASE) $(RL)/weigh.blood $(RL)/weigh_main.blood $(RL)/weights.blood $(RL)/weights.patch $(RL)/weights.sh
	@bash $(RL)/weights.sh --build witness

witness-weights: $(WS_BIN)/weights
	@bash $(RL)/weights.sh "" witness | cmp - $(WS)/weights.json
	@cat $(WS)/weights.json

witness-trace: $(WS_BIN)/lab-trial
	@bash $(RL)/trace.sh witness

.PHONY: witness-linux witness-fetch witness-peers verify-witness-linux
witness-linux: $(RB)/compare
	@sh $(RX)/node.sh witness table

witness-fetch: $(RB)/compare
	@bash $(RL)/collect.sh --fetch witness
	@bash $(RL)/job.sh --fetch witness

witness-peers: $(RB)/compare
	@cat $(WS)/peers.tsv

verify-witness-linux: $(RB)/compare
	@sh $(RX)/linux.sh witness
	@bash $(RL)/check.sh witness
	@set -eu; profile=witness; . $(RX)/pins.sh; \
	"$$tool" pr-omit "$$first" "$$second" "$$d/linux.json" | cmp - "$$d/omission.json"; \
	jq -es -f $(PV)/omission.jq "$$d/linux.json" "$$d/omission.json" >/dev/null

.PHONY: witness-phases verify-witness-phases
$(WS_BIN)/stages: $(WS_BASE) $(WS)/stages.sh $(WS)/stages.blood $(WS)/stage_main.blood
	@sh $(WS)/stages.sh >&2

witness-phases: $(WS_BIN)/stages
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@set -eu; tmp=$$(mktemp -d $(WS_BIN)/probe.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	bash $(WS)/phases.sh > "$$tmp/probe"; \
	jq -sce -f $(WS)/phases.jq "$$tmp/probe" $(WS)/mathlib.json

verify-witness-phases:
	@jq -sce -f $(WS)/phases.jq $(WS)/stages.json $(WS)/mathlib.json | cmp - $(WS)/phases.json
