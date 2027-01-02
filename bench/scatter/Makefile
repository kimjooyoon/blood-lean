include bench/inversion/Makefile
.DEFAULT_GOAL := verify-scatter
SCT := bench/scatter
SCT_BIN := .build/scatter
SCT_BASE := $(BD_BASE) $(SCT)/input.sha256 $(SCT)/applied.sha256 $(SCT)/slot.patch $(SG)/profile.sh
SCT_PROBES := $(SCT_BIN)/smoke $(SCT_BIN)/masks $(SCT_BIN)/audit $(SCT_BIN)/binders
SCT_TIMES := $(SCT_BIN)/measure $(SCT_BIN)/arena $(BD_BIN)/arena $(SCT_BIN)/lab-trial $(BD_BIN)/lab-trial $(SB)/lab-trial $(RB)/compare

$(SCT_BIN)/binders: $(wildcard bench/binders/*.blood)
$(SCT_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(SCT_BIN)/arena $(SCT_BIN)/smoke $(SCT_BIN)/binders: $(SCT_BASE) $(SG)/build.sh
	@sh $(SG)/build.sh $(@F) scatter >&2

$(SCT_BIN)/lab-trial: $(SCT_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh scatter >&2

$(SCT_BIN)/measure: $(RX_BENCH) $(CO)/paired.patch $(CO)/visit_pairs.blood $(SCT)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure scatter >&2

$(SCT_BIN)/meter: $(SCT_BASE) $(SCT)/meter.sh $(SCT)/mapping.blood $(SCT)/entry.blood $(SCT)/meter.patch bench/retention/trace.patch bench/retention/retention.blood $(RL)/weigh_main.blood
	@bash $(SCT)/meter.sh

$(SCT_BIN)/negatives: $(SCT_BASE) $(SCT)/meter.sh $(SCT)/negatives.blood $(SCT)/negative_main.blood
	@bash $(SCT)/meter.sh negatives

$(SCT_BIN)/masks: $(SCT_BASE) $(INV)/audit.sh $(INV)/masks.blood $(FS)/counts.blood $(RL)/weigh_main.blood
	@bash $(INV)/audit.sh scatter

$(SCT_BIN)/audit: $(SCT_BASE) $(BD)/audit.sh $(BD)/audit.patch $(BD)/audit.blood $(FS)/counts.blood $(RL)/weigh_main.blood
	@bash $(BD)/audit.sh scatter

.PHONY: scatter-proof scatter-replay scatter-stacks scatter-check scatter-sample scatter-library scatter-data verify-scatter
scatter-proof: $(SCT_BIN)/negatives $(SCT_BIN)/lab-trial $(SCT_BIN)/arena $(REF) $(EXPORT)
	@set -eu; tmp=$$(mktemp $(SCT_BIN)/proof.XXXXXXXX); trap 'rm -f "$$tmp"' EXIT; \
	bash $(SCT)/proof.sh > "$$tmp"; cmp "$$tmp" $(SCT)/proof.json

scatter-replay: $(SCT_BIN)/meter congruent-inputs
	@bash $(SCT)/replay.sh

scatter-stacks: $(BLOOD) congruent-inputs
	@bash $(SCT)/sample.sh

scatter-check: scatter-proof $(SCT_PROBES) $(SCT_BIN)/lab-trial $(SCT_BIN)/arena $(INV_BIN)/source $(BIN) $(LAB) $(REF) $(EXPORT) corpus-checks congruent-inputs
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(SCT)/check.sh

scatter-sample: $(SCT_TIMES) $(REF) $(EXPORT) congruent-inputs
	@set -eu; for i in kernel repeat; do $(SCT_BIN)/measure kernel > $(SCT_BIN)/$$i.json; done; \
	for key in total pairs; do $(SCT_BIN)/measure kernel pool $(SCT_BIN)/kernel.json $(SCT_BIN)/repeat.json $$key > $(SCT_BIN)/$$key.json; done; \
	cat $(SCT_BIN)/total.json $(SCT_BIN)/pairs.json

scatter-library: $(RB)/compare $(BD_BIN)/arena $(SCT_BIN)/arena
	@set -eu; for trial in mathlib mathlib2 mathlib3; do \
	$(RB)/compare mathlib-trial scatter > $(SCT_BIN)/$$trial.json; \
	$(RB)/compare mathlib-summary scatter $(SCT_BIN)/$$trial.json; done

scatter-data: $(SCT_BIN)/measure $(RB)/compare
	@set -eu; for key in total pairs; do $(SCT_BIN)/measure kernel pool $(SCT)/kernel.json $(SCT)/repeat.json $$key | cmp - $(SCT)/$$key.json; done
	@bash $(RL)/library.sh scatter | cmp - $(SCT)/library.json
	@bash $(SCT)/joint.sh | cmp - $(SCT)/joint.json
	@bash $(SCT)/summary.sh | cmp - $(SCT)/summary.json

verify-scatter: scatter-replay scatter-check scatter-data bounded-pages
	@cd $(SCT) && shasum -a 256 -c -s sha256 && cat summary.json
