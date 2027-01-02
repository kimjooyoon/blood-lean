TRIAL_TAG := span
TRIAL_PATCH := copy.patch
include bench/scatter/trial.mk

$(EXP_BIN)/reference $(EXP_BIN)/compact $(EXP_BIN)/collision: $(EXP_BASE) $(EXP)/build.sh $(EXP)/copy_audit.blood $(EXP)/table.blood
	@bash $(EXP)/build.sh $(@F)

.PHONY: span-extended
span-replay: $(EXP_BIN)/reference $(EXP_BIN)/compact $(EXP_BIN)/collision .build/arena-2027-01-01/sha256 congruent-inputs
	@bash $(EXP)/replay.sh quick | cmp - $(EXP)/quick.json
	@bash $(EXP)/corpus.sh | cmp - $(EXP)/corpus.json

span-extended: $(EXP_BIN)/reference $(EXP_BIN)/compact
	@bash $(EXP)/replay.sh extended | cmp - $(EXP)/extended.json
