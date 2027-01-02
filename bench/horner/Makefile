TRIAL_TAG := horner
TRIAL_PATCH := spine.patch
include bench/scatter/trial.mk

$(EXP_BIN)/collision: $(EXP)/table.blood $(EXP)/entry.blood
$(EXP_BIN)/reference $(EXP_BIN)/probe: $(EXP)/probes.patch bench/shared/visit.patch bench/shared/meter.blood bench/shared/entry.blood bench/retention/runs.blood
$(EXP_BIN)/reference $(EXP_BIN)/probe $(EXP_BIN)/collision: $(EXP_BASE) $(EXP)/build.sh $(RL)/weigh_main.blood
	@bash $(EXP)/build.sh $(@F)

horner-replay: $(EXP_BIN)/reference $(EXP_BIN)/probe $(EXP_BIN)/collision congruent-inputs
	@bash $(EXP)/replay.sh | cmp - $(EXP)/replay.json

.PHONY: horner-reverse horner-balance horner-order
horner-reverse: $(RB)/compare $(BD_BIN)/arena $(EXP_BIN)/arena
	@set -eu; for trial in reverse reverse2 reverse3; do \
	$(RB)/compare mathlib-trial horner-reverse > $(EXP_BIN)/$$trial.json; \
	$(RB)/compare mathlib-summary horner-reverse $(EXP_BIN)/$$trial.json; done

horner-balance: horner-library
	@$(MAKE) -s -f $(EXP)/Makefile horner-reverse
	@$(RB)/compare mathlib-pool horner $(EXP_BIN)

horner-order: $(RB)/compare
	@bash $(EXP)/order.sh

horner-data: horner-order
