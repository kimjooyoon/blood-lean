include bench/scatter/Makefile
.DEFAULT_GOAL := verify-$(TRIAL_TAG)
EXP := bench/$(TRIAL_TAG)
EXP_BIN := .build/$(TRIAL_TAG)
EXP_BASE := $(BD_BASE) $(EXP)/input.sha256 $(EXP)/applied.sha256 $(EXP)/$(TRIAL_PATCH) $(SG)/profile.sh
EXP_PROBES := $(EXP_BIN)/smoke $(EXP_BIN)/masks $(EXP_BIN)/audit $(EXP_BIN)/binders
EXP_TIMES := $(EXP_BIN)/measure $(EXP_BIN)/arena $(BD_BIN)/arena $(EXP_BIN)/lab-trial $(BD_BIN)/lab-trial $(SB)/lab-trial $(RB)/compare

$(EXP_BIN)/binders: $(wildcard bench/binders/*.blood)
$(EXP_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(EXP_BIN)/arena $(EXP_BIN)/smoke $(EXP_BIN)/binders: $(EXP_BASE) $(SG)/build.sh
	@sh $(SG)/build.sh $(@F) $(TRIAL_TAG) >&2

$(EXP_BIN)/lab-trial: $(EXP_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh $(TRIAL_TAG) >&2

$(EXP_BIN)/measure: $(EXP_BASE) $(RX_BENCH) $(CO)/paired.patch $(CO)/visit_pairs.blood $(EXP)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure $(TRIAL_TAG) >&2

$(EXP_BIN)/negatives: $(EXP_BASE) $(SCT)/meter.sh $(SCT)/negatives.blood $(SCT)/negative_main.blood
	@bash $(SCT)/meter.sh negatives $(TRIAL_TAG)

$(EXP_BIN)/masks: $(EXP_BASE) $(INV)/audit.sh $(INV)/masks.blood $(FS)/counts.blood $(RL)/weigh_main.blood
	@bash $(INV)/audit.sh $(TRIAL_TAG)

$(EXP_BIN)/audit: $(EXP_BASE) $(BD)/audit.sh $(BD)/audit.patch $(BD)/audit.blood $(FS)/counts.blood $(RL)/weigh_main.blood
	@bash $(BD)/audit.sh $(TRIAL_TAG)

.PHONY: $(TRIAL_TAG)-proof $(TRIAL_TAG)-replay $(TRIAL_TAG)-check $(TRIAL_TAG)-sample $(TRIAL_TAG)-library $(TRIAL_TAG)-data verify-$(TRIAL_TAG)
$(TRIAL_TAG)-proof: $(EXP_BIN)/negatives $(EXP_BIN)/lab-trial $(EXP_BIN)/arena $(REF) $(EXPORT)
	@set -eu; tmp=$$(mktemp $(EXP_BIN)/proof.XXXXXXXX); trap 'rm -f "$$tmp"' EXIT; \
	bash $(SCT)/proof.sh $(TRIAL_TAG) > "$$tmp"; cmp "$$tmp" $(EXP)/proof.json

$(TRIAL_TAG)-check: $(TRIAL_TAG)-proof $(EXP_PROBES) $(EXP_BIN)/lab-trial $(EXP_BIN)/arena $(INV_BIN)/source $(BIN) $(LAB) $(REF) $(EXPORT) corpus-checks congruent-inputs
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(SCT)/check.sh $(TRIAL_TAG)

$(TRIAL_TAG)-sample: $(EXP_TIMES) $(REF) $(EXPORT) congruent-inputs
	@set -eu; for i in kernel repeat; do $(EXP_BIN)/measure kernel > $(EXP_BIN)/$$i.json; done; \
	for key in total pairs; do $(EXP_BIN)/measure kernel pool $(EXP_BIN)/kernel.json $(EXP_BIN)/repeat.json $$key > $(EXP_BIN)/$$key.json; done; \
	cat $(EXP_BIN)/total.json $(EXP_BIN)/pairs.json

$(TRIAL_TAG)-library: $(RB)/compare $(BD_BIN)/arena $(EXP_BIN)/arena
	@set -eu; for trial in mathlib mathlib2 mathlib3; do \
	$(RB)/compare mathlib-trial $(TRIAL_TAG) > $(EXP_BIN)/$$trial.json; \
	$(RB)/compare mathlib-summary $(TRIAL_TAG) $(EXP_BIN)/$$trial.json; done

$(TRIAL_TAG)-data: $(EXP_BIN)/measure $(RB)/compare
	@set -eu; for key in total pairs; do $(EXP_BIN)/measure kernel pool $(EXP)/kernel.json $(EXP)/repeat.json $$key | cmp - $(EXP)/$$key.json; done
	@bash $(RL)/library.sh $(TRIAL_TAG) | cmp - $(EXP)/library.json
	@bash $(EXP)/summary.sh | cmp - $(EXP)/summary.json

verify-$(TRIAL_TAG): $(TRIAL_TAG)-replay $(TRIAL_TAG)-check $(TRIAL_TAG)-data bounded-pages
	@cd $(EXP) && shasum -a 256 -c -s sha256 && cat summary.json
