include bench/scatter/Makefile
.DEFAULT_GOAL := verify-span
SPN := bench/span
SPN_BIN := .build/span
SPN_BASE := $(BD_BASE) $(SPN)/input.sha256 $(SPN)/applied.sha256 $(SPN)/copy.patch $(SG)/profile.sh
SPN_PROBES := $(SPN_BIN)/smoke $(SPN_BIN)/masks $(SPN_BIN)/audit $(SPN_BIN)/binders
SPN_TIMES := $(SPN_BIN)/measure $(SPN_BIN)/arena $(BD_BIN)/arena $(SPN_BIN)/lab-trial $(BD_BIN)/lab-trial $(SB)/lab-trial $(RB)/compare

$(SPN_BIN)/binders: $(wildcard bench/binders/*.blood)
$(SPN_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(SPN_BIN)/arena $(SPN_BIN)/smoke $(SPN_BIN)/binders: $(SPN_BASE) $(SG)/build.sh
	@sh $(SG)/build.sh $(@F) span >&2

$(SPN_BIN)/lab-trial: $(SPN_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh span >&2

$(SPN_BIN)/measure: $(SPN_BASE) $(RX_BENCH) $(CO)/paired.patch $(CO)/visit_pairs.blood $(SPN)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure span >&2

$(SPN_BIN)/reference $(SPN_BIN)/compact $(SPN_BIN)/collision: $(SPN_BASE) $(SPN)/build.sh $(SPN)/copy_audit.blood $(SPN)/table.blood
	@bash $(SPN)/build.sh $(@F)

$(SPN_BIN)/negatives: $(SPN_BASE) $(SCT)/meter.sh $(SCT)/negatives.blood $(SCT)/negative_main.blood
	@bash $(SCT)/meter.sh negatives span

$(SPN_BIN)/masks: $(SPN_BASE) $(INV)/audit.sh $(INV)/masks.blood $(FS)/counts.blood $(RL)/weigh_main.blood
	@bash $(INV)/audit.sh span

$(SPN_BIN)/audit: $(SPN_BASE) $(BD)/audit.sh $(BD)/audit.patch $(BD)/audit.blood $(FS)/counts.blood $(RL)/weigh_main.blood
	@bash $(BD)/audit.sh span

.PHONY: span-proof span-replay span-extended span-check span-sample span-library span-data verify-span
span-proof: $(SPN_BIN)/negatives $(SPN_BIN)/lab-trial $(SPN_BIN)/arena $(REF) $(EXPORT)
	@set -eu; tmp=$$(mktemp $(SPN_BIN)/proof.XXXXXXXX); trap 'rm -f "$$tmp"' EXIT; \
	bash $(SCT)/proof.sh span > "$$tmp"; cmp "$$tmp" $(SPN)/proof.json

span-replay: $(SPN_BIN)/reference $(SPN_BIN)/compact $(SPN_BIN)/collision .build/arena-2027-01-01/sha256 congruent-inputs
	@bash $(SPN)/replay.sh quick | cmp - $(SPN)/quick.json
	@bash $(SPN)/corpus.sh | cmp - $(SPN)/corpus.json

span-extended: $(SPN_BIN)/reference $(SPN_BIN)/compact
	@bash $(SPN)/replay.sh extended | cmp - $(SPN)/extended.json

span-check: span-proof $(SPN_PROBES) $(SPN_BIN)/lab-trial $(SPN_BIN)/arena $(INV_BIN)/source $(BIN) $(LAB) $(REF) $(EXPORT) corpus-checks congruent-inputs
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(SCT)/check.sh span

span-sample: $(SPN_TIMES) $(REF) $(EXPORT) congruent-inputs
	@set -eu; for i in kernel repeat; do $(SPN_BIN)/measure kernel > $(SPN_BIN)/$$i.json; done; \
	for key in total pairs; do $(SPN_BIN)/measure kernel pool $(SPN_BIN)/kernel.json $(SPN_BIN)/repeat.json $$key > $(SPN_BIN)/$$key.json; done; \
	cat $(SPN_BIN)/total.json $(SPN_BIN)/pairs.json

span-library: $(RB)/compare $(BD_BIN)/arena $(SPN_BIN)/arena
	@set -eu; for trial in mathlib mathlib2 mathlib3; do \
	$(RB)/compare mathlib-trial span > $(SPN_BIN)/$$trial.json; \
	$(RB)/compare mathlib-summary span $(SPN_BIN)/$$trial.json; done

span-data: $(SPN_BIN)/measure $(RB)/compare
	@set -eu; for key in total pairs; do $(SPN_BIN)/measure kernel pool $(SPN)/kernel.json $(SPN)/repeat.json $$key | cmp - $(SPN)/$$key.json; done
	@bash $(RL)/library.sh span | cmp - $(SPN)/library.json
	@bash $(SPN)/summary.sh | cmp - $(SPN)/summary.json

verify-span: span-replay span-check span-data bounded-pages
	@cd $(SPN) && shasum -a 256 -c -s sha256 && cat summary.json
