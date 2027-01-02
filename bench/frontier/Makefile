include bench/congruent/Makefile
.DEFAULT_GOAL := frontier-build
FR := bench/frontier
FR_BIN := .build/frontier
FR_BASE := $(CG_BASE) $(FR)/input.sha256 $(FR)/applied.sha256 $(FR)/resume.patch $(SG)/build.sh
FR_AGENT := $(CG_AGENT) $(FR)/graph.patch $(FR)/pages.sha256 $(FR)/pages.blood

.PHONY: frontier-build frontier-verify-data frontier-proof frontier-smoke frontier-audit frontier-check frontier-coverage frontier-pages frontier-dist verify-frontier
frontier-build: $(FR_BIN)/arena $(FR_BIN)/lab-trial $(FR_BIN)/measure $(FR_BIN)/blood-lean

$(FR_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(FR_BIN)/shadow: $(AP)/audit.patch $(wildcard $(AP)/audit_*.blood)
$(FR_BIN)/binders: $(wildcard bench/binders/*.blood)
$(FR_BIN)/arena $(FR_BIN)/smoke $(FR_BIN)/binders $(FR_BIN)/shadow: $(FR_BASE)
	@sh $(SG)/build.sh $(@F) frontier >&2

$(FR_BIN)/lab-trial: $(FR_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh frontier >&2

$(FR_BIN)/measure: $(RX_BENCH) $(CO)/paired.patch $(CO)/visit_pairs.blood $(FR)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure frontier >&2

$(FR_BIN)/blood-lean: $(FR_BASE) $(FR_AGENT)
	@sh agent/build.sh blood-lean frontier >&2

$(FR_BIN)/replay: $(FR_BASE) $(CG)/probe.sh $(CG)/replay.patch $(CG)/replay.blood $(FS)/counts.blood $(RL)/weigh_main.blood
	@bash $(CG)/probe.sh replay frontier

$(FR_BIN)/audit: $(FR)/audit.patch $(FR)/audit.blood $(RL)/weigh_main.blood
$(FR_BIN)/timing: $(FR)/timing.patch
$(FR_BIN)/attempts $(FR_BIN)/extended: $(FR)/attempts.patch
$(FR_BIN)/audit $(FR_BIN)/timing $(FR_BIN)/attempts $(FR_BIN)/extended: $(FR_BASE) $(FR)/probe.sh
	@bash $(FR)/probe.sh $(@F)

frontier-proof: congruent-proof
	@lean -DwarningAsError=true $(FR)/Frontier.lean
	@lean -DwarningAsError=true $(FR)/Bounds.lean

frontier-audit: $(FR_BIN)/audit $(RD)/Golden.ndjson.gz
	@bash $(FR)/audit.sh | cmp - $(FR)/audit.json

frontier-smoke: $(FR_BIN)/smoke $(RD)/Golden.ndjson.gz $(FS)/golden.json $(CG)/CongruentTest.ndjson.gz $(CG)/test.json
	@set -eu; tmp=$$(mktemp -d $(FR_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(FR_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; cmp "$$tmp/result" $(FS)/golden.json
	@bash $(AP)/controls.sh smoke frontier
	@bash $(RT)/test.sh smoke frontier | cmp - $(RT)/test.json
	@bash $(RL)/test.sh smoke frontier | cmp - $(RL)/test.json
	@bash $(PV)/test.sh smoke frontier | cmp - $(PV)/test.json
	@bash $(WS)/test.sh smoke frontier | cmp - $(CO)/witness.json
	@bash $(TR)/test.sh smoke frontier | cmp - $(TR)/test.json
	@bash $(CO)/test.sh smoke frontier | cmp - $(CO)/test.json
	@bash $(FS)/test.sh smoke frontier | cmp - $(FS)/test.json
	@bash $(PV)/equality.sh smoke frontier | cmp - $(PV)/equality.json
	@set -eu; tmp=$$(mktemp); trap 'rm -f "$$tmp"' EXIT; \
	bash $(CG)/test.sh smoke frontier > "$$tmp"; jq -c 'del(.audit)' $(CG)/test.json | cmp - "$$tmp"

frontier-coverage: $(FR_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(FR_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(FR_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(FR_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(FR_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(FR_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

frontier-check: frontier-build frontier-proof frontier-audit $(FR_BIN)/replay $(FR_BIN)/smoke $(FR_BIN)/shadow $(FR_BIN)/binders $(BIN) $(LAB) $(EXPORT) $(REF)
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash bench/lens/wire.sh $(FR_BIN)/blood-lean | cmp - bench/lens/wire.json
	@bash $(RT)/test.sh full frontier | cmp - $(RT)/test.json
	@bash $(RL)/test.sh full frontier | cmp - $(RL)/test.json
	@bash $(PV)/test.sh full frontier | cmp - $(PV)/test.json
	@bash $(WS)/test.sh full frontier | cmp - $(CO)/witness.json
	@bash $(TR)/test.sh full frontier | cmp - $(TR)/test.json
	@bash $(CO)/test.sh full frontier | cmp - $(CO)/test.json
	@bash $(FS)/test.sh full frontier | cmp - $(FS)/test.json
	@bash $(PV)/equality.sh full frontier | cmp - $(PV)/equality.json
	@bash $(AP)/audit.sh frontier | cmp - $(AP)/audit.json
	@bash $(AP)/controls.sh full frontier | cmp - $(FR)/controls.json
	@bash $(RX)/pipe.sh frontier
	@bash $(BU)/boundary.sh frontier
	@bash $(BU)/transport.sh frontier | cmp - $(FR)/transport.json
	@sh $(SG)/check.sh frontier
	@bash $(CG)/test.sh full frontier | cmp - $(CG)/test.json

frontier-pages: $(FR_BIN)/blood-lean
	@bash $(FR)/wire.sh | cmp - $(FR)/wire.json

frontier-verify-data: $(RB)/compare $(FR_BIN)/measure
	@bash bench/reserve/run.sh verify frontier | cmp - $(FR)/effect.json
	@$(FR_BIN)/measure kernel pool $(FR)/kernel.json $(FR)/repeat.json total | cmp - $(FR)/wtn.json
	@bash $(CO)/pairs.sh frontier | cmp - $(FR)/pairs.json
	@sh $(FD)/verify-mathlib.sh frontier
	@bash $(RL)/library.sh frontier | cmp - $(FR)/library.json
	@bash $(FR)/timing.sh verify | cmp - $(FR)/timing.json
	@bash $(FR)/bounds.sh | cmp - $(FR)/bounds.json
	@bash $(FR)/summary.sh | cmp - $(FR)/summary.json

verify-frontier: frontier-verify-data frontier-pages frontier-proof frontier-smoke frontier-audit
	@cd $(FR) && shasum -a 256 -c -s sha256

frontier-dist: $(FR_BIN)/arena verify-frontier
	@sh $(RT)/dist.sh frontier

.PHONY: frontier-sample frontier-mathlib frontier-stream frontier-timing frontier-attempts
frontier-attempts: $(FR_BIN)/attempts $(FR_BIN)/extended congruent-inputs
	@bash $(FR)/attempts.sh | cmp - $(FR)/attempts.json

frontier-sample: $(FR_BIN)/arena $(FR_BIN)/measure $(FR_BIN)/lab-trial $(CG_BIN)/arena $(CG_BIN)/lab-trial $(SB)/lab-trial $(REF) $(EXPORT) .build/arena-2027-01-01/sha256
	@if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi
	@bash bench/reserve/run.sh run frontier
	@set -eu; for sample in kernel repeat; do $(FR_BIN)/measure kernel > $(FR_BIN)/$$sample.json; done
	@$(FR_BIN)/measure kernel pool $(FR_BIN)/kernel.json $(FR_BIN)/repeat.json total
	@$(FR_BIN)/measure kernel pool $(FR_BIN)/kernel.json $(FR_BIN)/repeat.json pairs

frontier-mathlib: $(RB)/compare $(CG_BIN)/arena $(FR_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial frontier

frontier-stream: $(FR_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh frontier

frontier-timing: $(FR_BIN)/timing congruent-inputs
	@bash $(FR)/timing.sh run

.PHONY: frontier-linux frontier-fetch frontier-peers verify-frontier-linux
frontier-linux: $(RB)/compare
	@sh $(RX)/node.sh frontier table

frontier-fetch: $(RB)/compare
	@bash $(RL)/collect.sh --fetch frontier
	@bash $(RL)/job.sh --fetch frontier
	@bash $(FR)/sources.sh

frontier-peers: $(RB)/compare
	@cat $(FR)/peers.tsv

frontier-platform: $(RB)/compare
	@bash $(TR)/platform.sh frontier

.PHONY: frontier-platform
verify-frontier: verify-frontier-linux
verify-frontier-linux: $(RB)/compare
	@KEY=@all sh $(RX)/node.sh frontier table | cmp - $(FR)/inputs.tsv
	@bash $(FS)/gap.sh "" frontier >/dev/null
	@bash $(TR)/platform.sh frontier | cmp - $(FR)/platform.json
	@sh $(RX)/linux.sh frontier
	@bash $(RL)/check.sh frontier
	@bash $(FR)/sources.sh
	@set -eu; profile=frontier; . $(RX)/pins.sh; \
	"$$tool" pr-omit "$$first" "$$second" "$$d/linux.json" | cmp - "$$d/omission.json"; \
	jq -es -f $(PV)/omission.jq "$$d/linux.json" "$$d/omission.json" >/dev/null

.PHONY: frontier-gap
frontier-gap: $(RB)/compare
	@bash $(FS)/gap.sh "" frontier
