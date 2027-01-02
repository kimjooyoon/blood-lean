include bench/fields/Makefile
.DEFAULT_GOAL := congruent-build
CG := bench/congruent
CG_BIN := .build/congruent
CG_BASE := $(FS_BASE) $(CG)/input.sha256 $(CG)/applied.sha256 $(CG)/congruence.patch $(CG)/judgment.blood $(SG)/profile.sh
CG_AGENT := $(FS_AGENT) $(CG)/graph.patch $(CG)/pages.sha256 $(CG)/pages.blood

.PHONY: congruent-build congruent-smoke congruent-proof congruent-check congruent-coverage congruent-audit congruent-pages verify-congruent congruent-dist
congruent-build: $(CG_BIN)/arena $(CG_BIN)/lab-trial $(CG_BIN)/measure $(CG_BIN)/blood-lean

$(CG_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(CG_BIN)/shadow: $(AP)/audit.patch $(wildcard $(AP)/audit_*.blood)
$(CG_BIN)/binders: $(wildcard bench/binders/*.blood)
$(CG_BIN)/arena $(CG_BIN)/smoke $(CG_BIN)/binders $(CG_BIN)/shadow: $(CG_BASE)
	@sh $(SG)/build.sh $(@F) congruent >&2

$(CG_BIN)/lab-trial: $(CG_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh congruent >&2

$(CG_BIN)/measure: $(RX_BENCH) $(CO)/paired.patch $(CO)/visit_pairs.blood $(CG)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure congruent >&2

$(CG_BIN)/blood-lean: $(CG_BASE) $(CG_AGENT)
	@sh agent/build.sh blood-lean congruent >&2

$(CG_BIN)/replay: $(FS)/counts.blood $(CG)/replay.blood $(CG)/replay.patch
$(CG_BIN)/counters: $(CG)/counters.patch
$(CG_BIN)/counters $(CG_BIN)/weights: $(RL)/weights.blood $(RL)/weights.patch
$(CG_BIN)/replay $(CG_BIN)/weights $(CG_BIN)/counters: $(CG_BASE) $(CG)/probe.sh $(RL)/weigh.blood $(RL)/weigh_main.blood
	@bash $(CG)/probe.sh $(@F)

congruent-smoke: $(CG_BIN)/smoke $(RD)/Golden.ndjson.gz $(FS)/golden.json $(CG)/CongruentTest.ndjson.gz $(CG)/test.json
	@set -eu; tmp=$$(mktemp -d $(CG_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(CG_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; cmp "$$tmp/result" $(FS)/golden.json
	@bash $(AP)/controls.sh smoke congruent
	@bash $(RT)/test.sh smoke congruent | cmp - $(RT)/test.json
	@bash $(RL)/test.sh smoke congruent | cmp - $(RL)/test.json
	@bash $(PV)/test.sh smoke congruent | cmp - $(PV)/test.json
	@bash $(WS)/test.sh smoke congruent | cmp - $(CO)/witness.json
	@bash $(TR)/test.sh smoke congruent | cmp - $(TR)/test.json
	@bash $(CO)/test.sh smoke congruent | cmp - $(CO)/test.json
	@bash $(FS)/test.sh smoke congruent | cmp - $(FS)/test.json
	@bash $(PV)/equality.sh smoke congruent | cmp - $(PV)/equality.json
	@set -eu; tmp=$$(mktemp); trap 'rm -f "$$tmp"' EXIT; \
	bash $(CG)/test.sh smoke > "$$tmp"; jq -c 'del(.audit)' $(CG)/test.json | cmp - "$$tmp"

congruent-proof: fields-proof
	@lean -DwarningAsError=true $(CG)/Congruence.lean

congruent-audit: $(CG_BIN)/counters $(CG_BIN)/replay $(CG_BIN)/weights $(FS_BIN)/weights congruent-inputs
	@bash $(CG)/audit.sh replay | cmp - $(CG)/replay.json
	@bash $(CG)/audit.sh weights | cmp - $(CG)/weights.json
	@bash $(CG)/counters.sh | cmp - $(CG)/counters.json

.PHONY: congruent-counters congruent-inputs
congruent-inputs: .build/arena-2027-01-01/sha256
	@if ! test -s .build/wtn/Chain.ndjson || ! test -s .build/wtn/Budget.ndjson; then $(MAKE) -s wtn >&2; fi

congruent-counters: $(CG_BIN)/counters $(CG_BIN)/weights congruent-inputs
	@bash $(CG)/counters.sh

congruent-coverage: $(CG_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(CG_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(CG_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(CG_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(CG_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(CG_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

congruent-check: congruent-build congruent-proof congruent-audit $(CG_BIN)/smoke $(CG_BIN)/shadow $(CG_BIN)/binders $(BIN) $(LAB) $(EXPORT) $(REF)
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash bench/lens/wire.sh $(CG_BIN)/blood-lean | cmp - bench/lens/wire.json
	@bash $(RT)/test.sh full congruent | cmp - $(RT)/test.json
	@bash $(RL)/test.sh full congruent | cmp - $(RL)/test.json
	@bash $(PV)/test.sh full congruent | cmp - $(PV)/test.json
	@bash $(WS)/test.sh full congruent | cmp - $(CO)/witness.json
	@bash $(TR)/test.sh full congruent | cmp - $(TR)/test.json
	@bash $(CO)/test.sh full congruent | cmp - $(CO)/test.json
	@bash $(FS)/test.sh full congruent | cmp - $(FS)/test.json
	@bash $(PV)/equality.sh full congruent | cmp - $(PV)/equality.json
	@bash $(AP)/audit.sh congruent | cmp - $(AP)/audit.json
	@bash $(AP)/controls.sh full congruent | cmp - $(CG)/controls.json
	@bash $(RX)/pipe.sh congruent
	@bash $(BU)/boundary.sh congruent
	@bash $(BU)/transport.sh congruent | cmp - $(CG)/transport.json
	@sh $(SG)/check.sh congruent
	@bash $(CG)/test.sh full | cmp - $(CG)/test.json

congruent-pages: $(CG_BIN)/blood-lean
	@bash $(CG)/wire.sh | cmp - $(CG)/wire.json

verify-congruent: $(RB)/compare $(CG_BIN)/measure congruent-pages congruent-proof congruent-smoke
	@bash bench/reserve/run.sh verify congruent | cmp - $(CG)/effect.json
	@$(CG_BIN)/measure kernel pool $(CG)/kernel.json $(CG)/repeat.json total | cmp - $(CG)/wtn.json
	@bash $(CO)/pairs.sh congruent | cmp - $(CG)/pairs.json
	@sh $(FD)/verify-mathlib.sh congruent
	@bash $(RL)/library.sh congruent | cmp - $(CG)/library.json
	@bash $(CG)/summary.sh | cmp - $(CG)/summary.json
	@cd $(CG) && shasum -a 256 -c -s sha256

congruent-dist: $(CG_BIN)/arena verify-congruent
	@sh $(RT)/dist.sh congruent

.PHONY: congruent-sample congruent-mathlib congruent-stream
congruent-sample: $(CG_BIN)/arena $(CG_BIN)/measure $(CG_BIN)/lab-trial $(FS_BIN)/arena $(FS_BIN)/lab-trial $(SB)/lab-trial $(REF) $(EXPORT) .build/arena-2027-01-01/sha256
	@if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi
	@bash bench/reserve/run.sh run congruent
	@set -eu; for sample in kernel repeat; do $(CG_BIN)/measure kernel > $(CG_BIN)/$$sample.json; done
	@$(CG_BIN)/measure kernel pool $(CG_BIN)/kernel.json $(CG_BIN)/repeat.json total
	@$(CG_BIN)/measure kernel pool $(CG_BIN)/kernel.json $(CG_BIN)/repeat.json pairs

congruent-mathlib: $(RB)/compare $(FS_BIN)/arena $(CG_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial congruent

congruent-stream: $(CG_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh congruent

.PHONY: congruent-linux congruent-fetch congruent-peers verify-congruent-linux
congruent-linux: $(RB)/compare
	@sh $(RX)/node.sh congruent table

congruent-fetch: $(RB)/compare
	@bash $(RL)/collect.sh --fetch congruent
	@bash $(RL)/job.sh --fetch congruent

congruent-peers: $(RB)/compare
	@cat $(CG)/peers.tsv

congruent-platform: $(RB)/compare
	@bash $(TR)/platform.sh congruent

.PHONY: congruent-platform
verify-congruent: verify-congruent-linux
verify-congruent-linux: $(RB)/compare
	@KEY=@all sh $(RX)/node.sh congruent table | cmp - $(CG)/inputs.tsv
	@bash $(FS)/gap.sh "" congruent >/dev/null
	@bash $(TR)/platform.sh congruent | cmp - $(CG)/platform.json
	@sh $(RX)/linux.sh congruent
	@bash $(RL)/check.sh congruent
	@set -eu; profile=congruent; . $(RX)/pins.sh; \
	"$$tool" pr-omit "$$first" "$$second" "$$d/linux.json" | cmp - "$$d/omission.json"; \
	jq -es -f $(PV)/omission.jq "$$d/linux.json" "$$d/omission.json" >/dev/null

.PHONY: congruent-gap
congruent-gap: $(RB)/compare
	@bash $(FS)/gap.sh "" congruent
