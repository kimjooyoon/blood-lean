include bench/frontier/Makefile
.DEFAULT_GOAL := verify-shared
SH_DIR := bench/shared
SH_BIN := .build/shared

.PHONY: shared-proof shared-report shared-replay verify-shared
$(SH_BIN)/meter: $(FR_BASE) $(SH_DIR)/build.sh $(SH_DIR)/entry.blood $(SH_DIR)/meter.blood $(SH_DIR)/visit.patch bench/retention/runs.blood $(RL)/weigh_main.blood
	@bash $(SH_DIR)/build.sh

shared-proof:
	@lean -DwarningAsError=true $(SH_DIR)/Projection.lean

shared-report:
	@bash $(SH_DIR)/report.sh

shared-replay: $(SH_BIN)/meter congruent-inputs
	@bash $(SH_DIR)/test.sh

verify-shared: shared-proof shared-replay frontier-pages
	@cd $(SH_DIR) && shasum -a 256 -c -s sha256
