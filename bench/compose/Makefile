include bench/trail/Makefile
.DEFAULT_GOAL := compose-build
CO := bench/compose
CO_BIN := .build/compose
CO_BASE := $(TR_BASE) $(CO)/input.sha256 $(CO)/applied.sha256 $(CO)/cases.patch $(CO)/compose.blood $(SG)/build.sh
CO_AGENT := $(TR_AGENT) $(CO)/graph.patch $(CO)/pages.sha256 $(CO)/pages.blood
.PHONY: compose-build compose-smoke compose-proof compose-coverage compose-check compose-audit compose-pages compose-dist verify-compose
compose-build: $(CO_BIN)/arena $(CO_BIN)/lab-trial $(CO_BIN)/blood-lean

$(CO_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(CO_BIN)/shadow: $(AP)/audit.patch $(wildcard $(AP)/audit_*.blood)
$(CO_BIN)/binders: $(wildcard bench/binders/*.blood)
$(CO_BIN)/arena $(CO_BIN)/shadow $(CO_BIN)/binders $(CO_BIN)/smoke: $(CO_BASE)
	@sh $(SG)/build.sh $(@F) compose >&2

$(CO_BIN)/measure: $(RX_BENCH) $(CO)/paired.patch $(CO)/visit_pairs.blood $(CO)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure compose >&2

$(CO_BIN)/lab-trial: $(CO_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh compose >&2

$(CO_BIN)/blood-lean: $(CO_BASE) $(CO_AGENT)
	@sh agent/build.sh blood-lean compose >&2

compose-smoke: $(CO_BIN)/smoke $(RD)/Golden.ndjson.gz $(CO)/golden.json
	@set -eu; tmp=$$(mktemp -d $(CO_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(CO_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; cmp "$$tmp/result" $(CO)/golden.json
	@bash $(AP)/controls.sh smoke compose
	@bash $(RT)/test.sh smoke compose | cmp - $(RT)/test.json
	@bash $(RL)/test.sh smoke compose | cmp - $(RL)/test.json
	@bash $(PV)/test.sh smoke compose | cmp - $(PV)/test.json
	@bash $(WS)/test.sh smoke compose | cmp - $(CO)/witness.json
	@bash $(TR)/test.sh smoke compose | cmp - $(TR)/test.json
	@bash $(CO)/test.sh smoke | cmp - $(CO)/test.json
	@bash $(PV)/equality.sh smoke compose | cmp - $(PV)/equality.json

compose-proof: trail-proof
	@lean -DwarningAsError=true $(CO)/Compose.lean

compose-audit: $(CO_BIN)/lab-trial .build/arena-2027-01-01/sha256
	@bash $(RL)/audit.sh compose | cmp - $(CO)/audit.json
	@bash $(CO)/replay.sh | cmp - $(CO)/replay.json

compose-coverage: $(CO_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(CO_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(CO_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(CO_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(CO_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(CO_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

compose-check: compose-build compose-proof compose-audit $(CO_BIN)/smoke $(CO_BIN)/shadow $(CO_BIN)/binders $(BIN) $(LAB) $(EXPORT) $(REF)
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash bench/lens/wire.sh $(CO_BIN)/blood-lean | cmp - bench/lens/wire.json
	@bash $(RT)/test.sh full compose | cmp - $(RT)/test.json
	@bash $(RL)/test.sh full compose | cmp - $(RL)/test.json
	@bash $(PV)/test.sh full compose | cmp - $(PV)/test.json
	@bash $(WS)/test.sh full compose | cmp - $(CO)/witness.json
	@bash $(TR)/test.sh full compose | cmp - $(TR)/test.json
	@bash $(CO)/test.sh full | cmp - $(CO)/test.json
	@bash $(PV)/equality.sh full compose | cmp - $(PV)/equality.json
	@bash $(AP)/audit.sh compose | cmp - $(AP)/audit.json
	@bash $(AP)/controls.sh full compose | cmp - $(CO)/controls.json
	@bash $(RX)/pipe.sh compose
	@bash $(BU)/boundary.sh compose
	@bash $(BU)/transport.sh compose | cmp - $(CO)/transport.json
	@sh $(SG)/check.sh compose

compose-pages: $(CO_BIN)/blood-lean $(CO_BIN)/measure $(RB)/compare
	@bash $(PIPE)/verify-pages.sh compose | cmp - $(CO)/wire.json

verify-compose: compose-pairs verify-compose-linux compose-proof compose-smoke compose-pages
	@bash $(RT)/verify.sh verify compose
	@sh $(FD)/verify-mathlib.sh compose
	@bash $(RL)/library.sh compose | cmp - $(CO)/library.json
	@cd $(CO) && shasum -a 256 -c -s sha256

.PHONY: compose-repro
compose-repro: bootstrap
	@set -eu; want=$$(jq -er .candidate $(CO)/ci.json); \
	for n in 1 2; do \
	    sh $(SG)/build.sh arena compose >&2; \
	    printf '%s  %s\n' "$$want" $(CO_BIN)/arena | shasum -a 256 -c -s; \
	done; jq -cn --arg sha "$$want" '{builds:2,platform:"macos-arm64",matches_measured:true,sha256:$$sha}'

compose-dist: $(CO_BIN)/arena verify-compose
	@sh $(RT)/dist.sh compose

.PHONY: compose-ci compose-kernel compose-mathlib compose-stream
compose-ci: $(TR_BIN)/arena $(CO_BIN)/arena $(CO_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(CO_BIN)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(CO_BIN)/measure run ci "$$tmp"

compose-kernel: $(SB)/lab-trial $(TR_BIN)/lab-trial $(CO_BIN)/lab-trial $(CO_BIN)/measure $(REF)
	@$(CO_BIN)/measure kernel

compose-mathlib: $(RB)/compare $(TR_BIN)/arena $(CO_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial compose

compose-stream: $(CO_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh compose

.PHONY: compose-pairs
compose-pairs: $(CO_BIN)/measure
	@bash $(CO)/pairs.sh | cmp - $(CO)/pairs.json

.PHONY: compose-weights compose-trace
$(CO_BIN)/weights: $(CO_BASE) $(RL)/weigh.blood $(RL)/weigh_main.blood $(RL)/weights.blood $(RL)/weights.patch $(RL)/weights.sh
	@bash $(RL)/weights.sh --build compose

compose-weights: $(CO_BIN)/weights
	@bash $(RL)/weights.sh "" compose | cmp - $(CO)/weights.json
	@cat $(CO)/weights.json

compose-trace: $(CO_BIN)/lab-trial
	@bash $(RL)/trace.sh compose

.PHONY: compose-linux compose-fetch compose-peers verify-compose-linux
compose-linux: $(RB)/compare
	@sh $(RX)/node.sh compose table

compose-fetch: $(RB)/compare
	@bash $(RL)/collect.sh --fetch compose
	@bash $(RL)/job.sh --fetch compose

compose-peers: $(RB)/compare
	@cat $(CO)/peers.tsv

compose-platform: $(RB)/compare
	@bash $(TR)/platform.sh compose

.PHONY: compose-platform
verify-compose-linux: $(RB)/compare
	@bash $(TR)/platform.sh compose | cmp - $(CO)/platform.json
	@sh $(RX)/linux.sh compose
	@bash $(RL)/check.sh compose
	@set -eu; profile=compose; . $(RX)/pins.sh; \
	"$$tool" pr-omit "$$first" "$$second" "$$d/linux.json" | cmp - "$$d/omission.json"; \
	jq -es -f $(PV)/omission.jq "$$d/linux.json" "$$d/omission.json" >/dev/null
