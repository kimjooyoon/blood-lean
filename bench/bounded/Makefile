include bench/frontier/Makefile
.DEFAULT_GOAL := bounded-build
BD := bench/bounded
BD_BIN := .build/bounded
BD_BASE := $(FR_BASE) $(BD)/input.sha256 $(BD)/applied.sha256 $(BD)/probe.patch

.PHONY: bounded-build bounded-proof bounded-test bounded-check bounded-sample bounded-mathlib bounded-data verify-bounded
bounded-build: $(BD_BIN)/arena $(BD_BIN)/lab-trial $(BD_BIN)/measure $(BD_BIN)/binders

$(BD_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(BD_BIN)/binders: $(wildcard bench/binders/*.blood)
$(BD_BIN)/shadow: $(AP)/audit.patch $(wildcard $(AP)/audit_*.blood)
$(BD_BIN)/arena $(BD_BIN)/smoke $(BD_BIN)/binders $(BD_BIN)/shadow: $(BD_BASE)
	@sh $(SG)/build.sh $(@F) bounded >&2

$(BD_BIN)/lab-trial: $(BD_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh bounded >&2

$(BD_BIN)/measure: $(RX_BENCH) $(CO)/paired.patch $(CO)/visit_pairs.blood $(BD)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure bounded >&2

$(BD_BIN)/audit: $(BD_BASE) $(BD)/audit.sh $(BD)/audit.patch $(BD)/audit.blood $(FS)/counts.blood $(RL)/weigh_main.blood
	@bash $(BD)/audit.sh

bounded-proof:
	@lean -DwarningAsError=true $(BD)/Bound.lean

bounded-test: $(BD_BIN)/audit $(BD_BIN)/arena $(BD_BIN)/smoke $(EXPORT) $(REF) congruent-inputs
	@bash $(BD)/test.sh

bounded-check: bounded-build bounded-proof $(BD_BIN)/replay $(BD_BIN)/shadow $(BIN) $(LAB) $(REF) $(EXPORT) $(BD_BIN)/audit $(BD_BIN)/smoke corpus-checks congruent-inputs
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@set -eu; tmp=$$(mktemp -d $(BD_BIN)/golden.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; $(REF) --environment "$$tmp/input" >/dev/null; \
	$(BD_BIN)/arena "$$tmp/input"; $(BD_BIN)/lab-trial branches "$$tmp/input" --serial > "$$tmp/final"; \
	cmp "$$tmp/final" $(BD)/golden.json
	@bash $(BD)/test.sh | cmp - $(BD)/test.json
	@sh $(SG)/check.sh bounded | cmp - $(BD)/local.json
	@$(BD_BIN)/lab-trial smoke | jq -e '.smoke=="ok"' >/dev/null
	@$(BD_BIN)/lab-trial memo | cmp - agent/memo.json
	@$(BD_BIN)/lab-trial schedule all | cmp - bench/scheduling.json
	@$(BD_BIN)/lab-trial semantics all | cmp - bench/semantics.json
	@bash $(RT)/test.sh full bounded | cmp - $(RT)/test.json
	@bash $(RL)/test.sh full bounded | cmp - $(RL)/test.json
	@bash $(PV)/test.sh full bounded | cmp - $(PV)/test.json
	@bash $(WS)/test.sh full bounded | cmp - $(CO)/witness.json
	@bash $(TR)/test.sh full bounded | cmp - $(TR)/test.json
	@bash $(CO)/test.sh full bounded | cmp - $(CO)/test.json
	@bash $(FS)/test.sh full bounded | cmp - $(FS)/test.json
	@bash $(PV)/equality.sh full bounded | cmp - $(PV)/equality.json
	@bash $(AP)/audit.sh bounded | cmp - $(AP)/audit.json
	@bash $(AP)/controls.sh full bounded | cmp - $(BD)/controls.json
	@bash $(RX)/pipe.sh bounded
	@bash $(BU)/boundary.sh bounded
	@bash $(BU)/transport.sh bounded | cmp - $(BD)/transport.json
	@bash $(CG)/test.sh full bounded | cmp - $(CG)/test.json

bounded-sample: bounded-build $(FR_BIN)/arena $(FR_BIN)/lab-trial $(SB)/lab-trial $(REF) $(EXPORT) congruent-inputs
	@if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi
	@set -eu; for sample in kernel repeat; do $(BD_BIN)/measure kernel > $(BD_BIN)/$$sample.json; done
	@$(BD_BIN)/measure kernel pool $(BD_BIN)/kernel.json $(BD_BIN)/repeat.json total
	@$(BD_BIN)/measure kernel pool $(BD_BIN)/kernel.json $(BD_BIN)/repeat.json pairs
	@bash bench/reserve/run.sh run bounded

bounded-mathlib: $(RB)/compare $(FR_BIN)/arena $(BD_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial bounded

bounded-data: $(BD_BIN)/measure $(RB)/compare
	@bash bench/reserve/run.sh verify bounded | cmp - $(BD)/effect.json
	@$(BD_BIN)/measure kernel pool $(BD)/kernel.json $(BD)/repeat.json total | cmp - $(BD)/wtn.json
	@bash $(CO)/pairs.sh bounded | cmp - $(BD)/pairs.json
	@bash $(RL)/library.sh bounded | cmp - $(BD)/library.json
	@bash $(BD)/summary.sh | cmp - $(BD)/summary.json

.PHONY: bounded-pages bounded-smoke bounded-dist
$(BD_BIN)/blood-lean: $(BD_BASE) $(FR_AGENT) $(BD)/graph.patch $(BD)/pages.sha256 $(BD)/pages.blood
	@sh agent/build.sh blood-lean bounded >&2

$(BD_BIN)/replay: $(BD_BASE) $(CG)/probe.sh $(CG)/replay.patch $(CG)/replay.blood $(FS)/counts.blood $(RL)/weigh_main.blood
	@bash $(CG)/probe.sh replay bounded

bounded-smoke: $(BD_BIN)/smoke $(BD)/BoundedTest.ndjson.gz $(BD)/test.json $(RD)/Golden.ndjson.gz $(BD)/golden.json $(CG)/CongruentTest.ndjson.gz $(CG)/test.json
	@set -eu; tmp=$$(mktemp -d $(BD_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(BD_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; cmp "$$tmp/result" $(BD)/golden.json
	@jq -e '.declarations==2330 and .eager.fallback==0 and .lazy.fallback==0 and .shadow.fallback==0 and .shadow.fired==.shadow.compared and .shadow.projected==.shadow.confirmed' $(BD)/golden.json >/dev/null
	@bash $(BD)/test.sh smoke
	@bash $(AP)/controls.sh smoke bounded
	@bash $(RT)/test.sh smoke bounded | cmp - $(RT)/test.json
	@bash $(RL)/test.sh smoke bounded | cmp - $(RL)/test.json
	@bash $(PV)/test.sh smoke bounded | cmp - $(PV)/test.json
	@bash $(WS)/test.sh smoke bounded | cmp - $(CO)/witness.json
	@bash $(TR)/test.sh smoke bounded | cmp - $(TR)/test.json
	@bash $(CO)/test.sh smoke bounded | cmp - $(CO)/test.json
	@bash $(FS)/test.sh smoke bounded | cmp - $(FS)/test.json
	@bash $(PV)/equality.sh smoke bounded | cmp - $(PV)/equality.json
	@set -eu; tmp=$$(mktemp); trap 'rm -f "$$tmp"' EXIT; \
	bash $(CG)/test.sh smoke bounded > "$$tmp"; jq -c 'del(.audit)' $(CG)/test.json | cmp - "$$tmp"

bounded-pages: $(BD_BIN)/blood-lean
	@bash $(BD)/wire.sh | cmp - $(BD)/wire.json

bounded-dist: $(BD_BIN)/arena verify-bounded
	@sh $(RT)/dist.sh bounded

verify-bounded: bounded-data bounded-check bounded-smoke bounded-pages
	@cd $(BD) && shasum -a 256 -c -s sha256
