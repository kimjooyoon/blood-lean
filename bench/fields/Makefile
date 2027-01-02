include bench/compose/Makefile
.DEFAULT_GOAL := fields-build
FS := bench/fields
FS_BIN := .build/fields
FS_BASE := $(CO_BASE) $(FS)/input.sha256 $(FS)/applied.sha256 $(FS)/cases.patch $(FS)/selection.blood $(SG)/build.sh
FS_AGENT := $(CO_AGENT) $(FS)/graph.patch $(FS)/pages.sha256 $(FS)/pages.blood
.PHONY: fields-build fields-smoke fields-proof fields-coverage fields-check fields-audit fields-pages fields-dist verify-fields
fields-build: $(FS_BIN)/arena $(FS_BIN)/lab-trial $(FS_BIN)/blood-lean

$(FS_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(FS_BIN)/shadow: $(AP)/audit.patch $(wildcard $(AP)/audit_*.blood)
$(FS_BIN)/binders: $(wildcard bench/binders/*.blood)
$(FS_BIN)/arena $(FS_BIN)/shadow $(FS_BIN)/binders $(FS_BIN)/smoke: $(FS_BASE)
	@sh $(SG)/build.sh $(@F) fields >&2

$(FS_BIN)/measure: $(RX_BENCH) $(CO)/paired.patch $(CO)/visit_pairs.blood $(FS)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure fields >&2

$(FS_BIN)/lab-trial: $(FS_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh fields >&2

$(FS_BIN)/blood-lean: $(FS_BASE) $(FS_AGENT)
	@sh agent/build.sh blood-lean fields >&2

fields-smoke: $(FS_BIN)/smoke $(RD)/Golden.ndjson.gz $(FS)/golden.json
	@set -eu; tmp=$$(mktemp -d $(FS_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(FS_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; cmp "$$tmp/result" $(FS)/golden.json
	@bash $(AP)/controls.sh smoke fields
	@bash $(RT)/test.sh smoke fields | cmp - $(RT)/test.json
	@bash $(RL)/test.sh smoke fields | cmp - $(RL)/test.json
	@bash $(PV)/test.sh smoke fields | cmp - $(PV)/test.json
	@bash $(WS)/test.sh smoke fields | cmp - $(CO)/witness.json
	@bash $(TR)/test.sh smoke fields | cmp - $(TR)/test.json
	@bash $(CO)/test.sh smoke fields | cmp - $(CO)/test.json
	@bash $(FS)/test.sh smoke | cmp - $(FS)/test.json
	@bash $(PV)/equality.sh smoke fields | cmp - $(PV)/equality.json

fields-proof: compose-proof
	@set -eu; tmp=$$(mktemp); trap 'rm -f "$$tmp"' EXIT; \
	lean -DwarningAsError=true $(FS)/Fields.lean > "$$tmp"; cmp "$$tmp" $(FS)/oracle.json

$(FS_BIN)/reject: $(FS_BASE) $(RL)/weigh.blood $(RL)/weigh_main.blood $(FS)/reject.blood $(FS)/reject.sh
	@bash $(FS)/reject.sh build

fields-audit: $(FS_BIN)/reject $(FS_BIN)/lab-trial .build/arena-2027-01-01/sha256
	@bash $(RL)/audit.sh fields | cmp - $(FS)/audit.json
	@bash $(CO)/replay.sh fields | cmp - $(FS)/replay.json
	@bash $(FS)/reject.sh | cmp - $(FS)/reject.json

fields-coverage: $(FS_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(FS_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(FS_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(FS_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(FS_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(FS_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

fields-check: fields-build fields-proof fields-audit fields-masks $(FS_BIN)/smoke $(FS_BIN)/shadow $(FS_BIN)/binders $(BIN) $(LAB) $(EXPORT) $(REF)
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash bench/lens/wire.sh $(FS_BIN)/blood-lean | cmp - bench/lens/wire.json
	@bash $(RT)/test.sh full fields | cmp - $(RT)/test.json
	@bash $(RL)/test.sh full fields | cmp - $(RL)/test.json
	@bash $(PV)/test.sh full fields | cmp - $(PV)/test.json
	@bash $(WS)/test.sh full fields | cmp - $(CO)/witness.json
	@bash $(TR)/test.sh full fields | cmp - $(TR)/test.json
	@bash $(CO)/test.sh full fields | cmp - $(CO)/test.json
	@bash $(FS)/test.sh full | cmp - $(FS)/test.json
	@bash $(PV)/equality.sh full fields | cmp - $(PV)/equality.json
	@bash $(AP)/audit.sh fields | cmp - $(AP)/audit.json
	@bash $(AP)/controls.sh full fields | cmp - $(FS)/controls.json
	@bash $(RX)/pipe.sh fields
	@bash $(BU)/boundary.sh fields
	@bash $(BU)/transport.sh fields | cmp - $(FS)/transport.json
	@sh $(SG)/check.sh fields

fields-pages: $(FS_BIN)/blood-lean $(FS_BIN)/measure $(RB)/compare
	@bash $(PIPE)/verify-pages.sh fields | cmp - $(FS)/wire.json

verify-fields: verify-fields-linux fields-pairs fields-proof fields-smoke fields-pages
	@bash $(RT)/verify.sh verify fields
	@sh $(FD)/verify-mathlib.sh fields
	@bash $(RL)/library.sh fields | cmp - $(FS)/library.json
	@cd $(FS) && shasum -a 256 -c -s sha256

.PHONY: fields-repro
fields-repro: bootstrap
	@set -eu; want=$$(jq -er .candidate $(FS)/ci.json); \
	for n in 1 2; do \
	    sh $(SG)/build.sh arena fields >&2; \
	    printf '%s  %s\n' "$$want" $(FS_BIN)/arena | shasum -a 256 -c -s; \
	done; jq -cn --arg sha "$$want" '{builds:2,platform:"macos-arm64",matches_measured:true,sha256:$$sha}'

fields-dist: $(FS_BIN)/arena verify-fields
	@sh $(RT)/dist.sh fields

.PHONY: fields-sample fields-mathlib fields-stream
fields-sample: $(CO_BIN)/arena $(FS_BIN)/arena $(FS_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256 $(SB)/lab-trial $(CO_BIN)/lab-trial $(FS_BIN)/lab-trial $(REF)
	@if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi
	@bash $(FS)/sample.sh

fields-mathlib: $(RB)/compare $(CO_BIN)/arena $(FS_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial fields

fields-stream: $(FS_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh fields

.PHONY: fields-pairs
fields-pairs: $(FS_BIN)/measure
	@bash $(CO)/pairs.sh fields | cmp - $(FS)/pairs.json

.PHONY: fields-weights fields-trace
$(FS_BIN)/weights: $(FS_BASE) $(RL)/weigh.blood $(RL)/weigh_main.blood $(RL)/weights.blood $(RL)/weights.patch $(RL)/weights.sh
	@bash $(RL)/weights.sh --build fields

fields-weights: $(FS_BIN)/weights
	@bash $(RL)/weights.sh "" fields | cmp - $(FS)/weights.json
	@cat $(FS)/weights.json

fields-trace: $(FS_BIN)/lab-trial
	@bash $(RL)/trace.sh fields

.PHONY: fields-masks
$(FS_BIN)/masks: $(FS_BASE) $(RL)/weigh.blood $(RL)/weigh_main.blood $(FS)/masks.blood $(FS)/masks.sh
	@bash $(FS)/masks.sh build

fields-masks: $(FS_BIN)/masks .build/arena-2027-01-01/sha256 $(RD)/Golden.ndjson.gz $(FS)/FieldsTest.ndjson.gz
	@bash $(FS)/masks.sh | cmp - $(FS)/masks.json
	@jq -c 'del(.rows)' $(FS)/masks.json

.PHONY: fields-limits
fields-limits: bootstrap .build/arena-2027-01-01/sha256
	@bash $(FS)/limits.sh | cmp - $(FS)/limits.json
	@jq -c 'del(.rows)' $(FS)/limits.json

.PHONY: fields-linux fields-fetch fields-peers verify-fields-linux
fields-linux: $(RB)/compare
	@sh $(RX)/node.sh fields table

fields-fetch: $(RB)/compare
	@bash $(RL)/collect.sh --fetch fields
	@bash $(RL)/job.sh --fetch fields

fields-peers: $(RB)/compare
	@cat $(FS)/peers.tsv

fields-platform: $(RB)/compare
	@bash $(TR)/platform.sh fields

.PHONY: fields-platform
verify-fields-linux: $(RB)/compare
	@bash $(FS)/gap.sh >/dev/null
	@bash $(TR)/platform.sh fields | cmp - $(FS)/platform.json
	@sh $(RX)/linux.sh fields
	@bash $(RL)/check.sh fields
	@set -eu; profile=fields; . $(RX)/pins.sh; \
	"$$tool" pr-omit "$$first" "$$second" "$$d/linux.json" | cmp - "$$d/omission.json"; \
	jq -es -f $(PV)/omission.jq "$$d/linux.json" "$$d/omission.json" >/dev/null

.PHONY: fields-gap
fields-gap: $(RB)/compare
	@bash $(FS)/gap.sh
