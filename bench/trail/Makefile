include bench/witness/Makefile
.DEFAULT_GOAL := trail-build
TR := bench/trail
TR_BIN := .build/trail
TR_BASE := $(WS_BASE) $(TR)/input.sha256 $(TR)/applied.sha256 $(TR)/cases.patch $(TR)/trail.blood $(SG)/build.sh
TR_AGENT := $(WS_AGENT) $(TR)/graph.patch $(TR)/pages.sha256 $(TR)/pages.blood
.PHONY: trail-build trail-smoke trail-proof trail-coverage trail-check trail-audit trail-pages trail-dist verify-trail
trail-build: $(TR_BIN)/arena $(TR_BIN)/lab-trial $(TR_BIN)/blood-lean

$(TR_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(TR_BIN)/shadow: $(AP)/audit.patch $(wildcard $(AP)/audit_*.blood)
$(TR_BIN)/binders: $(wildcard bench/binders/*.blood)
$(TR_BIN)/arena $(TR_BIN)/shadow $(TR_BIN)/binders $(TR_BIN)/smoke: $(TR_BASE)
	@sh $(SG)/build.sh $(@F) trail >&2

$(TR_BIN)/measure: $(RX_BENCH) $(TR)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure trail >&2

$(TR_BIN)/lab-trial: $(TR_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh trail >&2

$(TR_BIN)/blood-lean: $(TR_BASE) $(TR_AGENT)
	@sh agent/build.sh blood-lean trail >&2

trail-smoke: $(TR_BIN)/smoke $(RD)/Golden.ndjson.gz $(TR)/golden.json
	@set -eu; tmp=$$(mktemp -d $(TR_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(TR_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; cmp "$$tmp/result" $(TR)/golden.json
	@bash $(AP)/controls.sh smoke trail
	@bash $(RT)/test.sh smoke trail | cmp - $(RT)/test.json
	@bash $(RL)/test.sh smoke trail | cmp - $(RL)/test.json
	@bash $(PV)/test.sh smoke trail | cmp - $(PV)/test.json
	@bash $(WS)/test.sh smoke trail | cmp - $(WS)/test.json
	@bash $(TR)/test.sh smoke | cmp - $(TR)/test.json
	@bash $(PV)/equality.sh smoke trail | cmp - $(PV)/equality.json

trail-proof: witness-proof
	@lean -DwarningAsError=true $(TR)/Trail.lean

trail-audit: $(TR_BIN)/lab-trial .build/arena-2027-01-01/sha256
	@bash $(RL)/audit.sh trail | cmp - $(TR)/audit.json

trail-coverage: $(TR_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(TR_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(TR_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(TR_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(TR_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(TR_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

trail-check: trail-build trail-proof trail-audit $(TR_BIN)/smoke $(TR_BIN)/shadow $(TR_BIN)/binders $(BIN) $(LAB) $(EXPORT) $(REF)
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash bench/lens/wire.sh $(TR_BIN)/blood-lean | cmp - bench/lens/wire.json
	@bash $(RT)/test.sh full trail | cmp - $(RT)/test.json
	@bash $(RL)/test.sh full trail | cmp - $(RL)/test.json
	@bash $(PV)/test.sh full trail | cmp - $(PV)/test.json
	@bash $(WS)/test.sh full trail | cmp - $(WS)/test.json
	@bash $(TR)/test.sh full | cmp - $(TR)/test.json
	@bash $(PV)/equality.sh full trail | cmp - $(PV)/equality.json
	@bash $(AP)/audit.sh trail | cmp - $(AP)/audit.json
	@bash $(AP)/controls.sh full trail | cmp - $(TR)/controls.json
	@bash $(RX)/pipe.sh trail
	@bash $(BU)/boundary.sh trail
	@bash $(BU)/transport.sh trail | cmp - $(TR)/transport.json
	@sh $(SG)/check.sh trail

trail-pages: $(TR_BIN)/blood-lean $(TR_BIN)/measure $(RB)/compare
	@bash $(PIPE)/verify-pages.sh trail | cmp - $(TR)/wire.json

verify-trail: verify-trail-linux trail-proof trail-smoke trail-pages
	@bash $(RT)/verify.sh verify trail
	@sh $(FD)/verify-mathlib.sh trail
	@bash $(RL)/library.sh trail | cmp - $(TR)/library.json
	@cd $(TR) && shasum -a 256 -c -s sha256

.PHONY: trail-repro
trail-repro: bootstrap
	@set -eu; want=$$(jq -er .candidate $(TR)/ci.json); \
	for n in 1 2; do \
	    sh $(SG)/build.sh arena trail >&2; \
	    printf '%s  %s\n' "$$want" $(TR_BIN)/arena | shasum -a 256 -c -s; \
	done; jq -cn --arg sha "$$want" '{builds:2,platform:"macos-arm64",matches_measured:true,sha256:$$sha}'

trail-dist: $(TR_BIN)/arena verify-trail
	@sh $(RT)/dist.sh trail

.PHONY: trail-ci trail-kernel trail-mathlib trail-stream
trail-ci: $(WS_BIN)/arena $(TR_BIN)/arena $(TR_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(TR_BIN)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(TR_BIN)/measure run ci "$$tmp"

trail-kernel: $(SB)/lab-trial $(WS_BIN)/lab-trial $(TR_BIN)/lab-trial $(TR_BIN)/measure $(REF)
	@$(TR_BIN)/measure kernel

trail-mathlib: $(RB)/compare $(WS_BIN)/arena $(TR_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial trail

trail-stream: $(TR_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh trail

.PHONY: trail-weights trail-trace
$(TR_BIN)/weights: $(TR_BASE) $(RL)/weigh.blood $(RL)/weigh_main.blood $(RL)/weights.blood $(RL)/weights.patch $(RL)/weights.sh
	@bash $(RL)/weights.sh --build trail

trail-weights: $(TR_BIN)/weights
	@bash $(RL)/weights.sh "" trail | cmp - $(TR)/weights.json
	@cat $(TR)/weights.json

trail-trace: $(TR_BIN)/lab-trial
	@bash $(RL)/trace.sh trail

.PHONY: trail-linux trail-fetch trail-peers verify-trail-linux
trail-linux: $(RB)/compare
	@sh $(RX)/node.sh trail table

trail-fetch: $(RB)/compare
	@bash $(RL)/collect.sh --fetch trail
	@bash $(RL)/job.sh --fetch trail

trail-peers: $(RB)/compare
	@cat $(TR)/peers.tsv

trail-platform: $(RB)/compare
	@bash $(TR)/platform.sh

.PHONY: trail-platform
verify-trail-linux: $(RB)/compare
	@bash $(TR)/platform.sh | cmp - $(TR)/platform.json
	@sh $(RX)/linux.sh trail
	@bash $(RL)/check.sh trail
	@set -eu; profile=trail; . $(RX)/pins.sh; \
	"$$tool" pr-omit "$$first" "$$second" "$$d/linux.json" | cmp - "$$d/omission.json"; \
	jq -es -f $(PV)/omission.jq "$$d/linux.json" "$$d/omission.json" >/dev/null
