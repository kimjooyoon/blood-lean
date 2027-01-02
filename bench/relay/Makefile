include bench/route/Makefile
.DEFAULT_GOAL := relay

RL := bench/relay
RL_BIN := .build/relay
RL_BASE := $(RT_BASE) $(RL)/input.sha256 $(RL)/applied.sha256 $(RL)/cases.patch $(RL)/relay.blood $(SG)/profile.sh
.PHONY: relay relay-check relay-coverage relay-audit relay-ci relay-kernel relay-proof relay-rebuild relay-stream verify-relay relay-mathlib
relay: $(RL_BIN)/arena $(RL_BIN)/lab-trial $(RL_BIN)/blood-lean

$(RL_BIN)/arena: $(RL_BASE) $(filter-out bench/arena/build.sh,$(ROUND_DEPS)) $(SG)/build.sh
	@sh $(SG)/build.sh arena relay >&2

$(RL_BIN)/binders: $(RL_BASE) $(wildcard bench/binders/*.blood) $(SG)/build.sh
	@sh $(SG)/build.sh binders relay >&2

$(RL_BIN)/measure: $(RX_BENCH) $(RL)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure relay >&2

relay-rebuild: $(RL_BASE) $(SG)/build.sh $(RD)/profile.sh
	@set -eu; mkdir -p $(RL_BIN); tmp=$$(mktemp -d $(RL_BIN)/rebuild.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	sh $(SG)/build.sh arena relay >&2; cp $(RL_BIN)/arena "$$tmp/first"; \
	sh $(SG)/build.sh arena relay >&2; cmp "$$tmp/first" $(RL_BIN)/arena; shasum -a 256 $(RL_BIN)/arena

relay-ci: $(RT_BIN)/arena $(RL_BIN)/arena $(RL_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(RL_BIN)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(RL_BIN)/measure run ci "$$tmp"

relay-coverage: $(RL_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(RL_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(RL_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(RL_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(RL_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(RL_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

.PHONY: relay-mathlib
relay-mathlib: $(RB)/compare $(RT_BIN)/arena $(RL_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial relay

relay-stream: $(RL_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh relay

$(RL_BIN)/lab-trial: $(RL_BASE) $(RD)/Golden.ndjson.gz
	@sh $(AP)/lab.sh relay >&2

relay-kernel: $(SB)/lab-trial $(RT_BIN)/lab-trial $(RL_BIN)/lab-trial $(RL_BIN)/measure $(REF)
	@$(RL_BIN)/measure kernel

$(RL_BIN)/shadow: $(RL_BASE) $(SG)/build.sh $(AP)/audit.patch $(wildcard $(AP)/audit_*.blood)
	@sh $(SG)/build.sh shadow relay >&2

relay-proof:
	@lean -DwarningAsError=true $(RL)/Composition.lean

relay-audit: $(RL_BIN)/lab-trial .build/arena-2027-01-01/sha256
	@bash $(RL)/audit.sh | cmp - $(RL)/audit.json

relay-check: relay relay-proof relay-audit $(RL_BIN)/smoke $(RL_BIN)/shadow $(RL_BIN)/binders $(BIN) $(LAB) $(EXPORT) $(REF)
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash bench/lens/wire.sh $(RL_BIN)/blood-lean | cmp - bench/lens/wire.json
	@bash $(RT)/test.sh full relay | cmp - $(RT)/test.json
	@bash $(RL)/test.sh full | cmp - $(RL)/test.json
	@bash $(AP)/audit.sh relay | cmp - $(AP)/audit.json
	@bash $(AP)/controls.sh full relay | cmp - $(RL)/controls.json
	@bash $(RX)/pipe.sh relay
	@bash $(BU)/boundary.sh relay
	@bash $(BU)/transport.sh relay | cmp - $(RL)/transport.json
	@sh $(SG)/check.sh relay

verify-relay: relay-proof relay-smoke relay-pages verify-relay-linux $(RB)/compare $(RL_BIN)/measure
	@bash $(RT)/verify.sh verify relay
	@sh $(FD)/verify-mathlib.sh relay
	@bash $(RL)/library.sh | cmp - $(RL)/library.json
	@cd $(RL) && shasum -a 256 -c -s sha256

.PHONY: relay-smoke
$(RL_BIN)/smoke: $(RL_BASE) $(SG)/build.sh
	@sh $(SG)/build.sh smoke relay >&2

relay-smoke: $(RL_BIN)/smoke $(RD)/Golden.ndjson.gz $(RL)/golden.json $(RL)/RelayTest.ndjson.gz
	@set -eu; tmp=$$(mktemp -d $(RL_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(RL_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; \
	cmp "$$tmp/result" $(RL)/golden.json; cat "$$tmp/result"
	@bash $(AP)/controls.sh smoke relay
	@bash $(RT)/test.sh smoke relay | cmp - $(RT)/test.json
	@bash $(RL)/test.sh smoke | cmp - $(RL)/test.json

RL_AGENT := $(LENS_AGENT) $(AG_DEPS) $(foreach k,pipe burst nested apart route relay,bench/$(k)/graph.patch bench/$(k)/pages.sha256 bench/$(k)/pages.blood)
$(RL_BIN)/blood-lean: $(RL_BASE) $(RL_AGENT)
	@sh agent/build.sh blood-lean relay >&2

.PHONY: relay-pages relay-dist
relay-pages: $(RL_BIN)/blood-lean $(RL_BIN)/measure $(RB)/compare
	@bash $(PIPE)/verify-pages.sh relay | cmp - $(RL)/wire.json
	@cat $(RL)/wire.json

relay-dist: $(RL_BIN)/arena verify-relay
	@sh $(RT)/dist.sh relay

.PHONY: relay-weights relay-trace relay-linux relay-fetch relay-peers verify-relay-linux
$(RL_BIN)/weights: $(RL_BASE) $(RL)/weigh.blood $(RL)/weigh_main.blood $(RL)/weights.blood $(RL)/weights.patch $(RL)/weights.sh
	@bash $(RL)/weights.sh --build

relay-weights: $(RL_BIN)/weights
	@bash $(RL)/weights.sh | cmp - $(RL)/weights.json
	@cat $(RL)/weights.json

relay-trace: $(RL_BIN)/lab-trial
	@bash $(RL)/trace.sh

relay-linux: $(RB)/compare
	@sh $(RX)/node.sh relay table

relay-fetch: $(RB)/compare
	@bash $(RL)/collect.sh --fetch
	@bash $(RL)/job.sh --fetch

relay-peers: $(RB)/compare
	@cat $(RL)/peers.tsv

verify-relay-linux: $(RB)/compare
	@sh $(RX)/linux.sh relay
	@bash $(RL)/check.sh
