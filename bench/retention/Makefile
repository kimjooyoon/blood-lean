include bench/frontier/Makefile
.DEFAULT_GOAL := retention-build
CAP_DIR := bench/retention
CAP_BIN := .build/retention
CAP_BASE := $(FR_BASE) $(CAP_DIR)/input.sha256 $(CAP_DIR)/applied.sha256 $(CAP_DIR)/split.patch

.PHONY: retention-build retention-proof retention-trace retention-data retention-check retention-sample verify-retention
retention-build: $(CAP_BIN)/trial $(CAP_BIN)/count $(CAP_BIN)/arena $(CAP_BIN)/lab-trial $(CAP_BIN)/measure $(FR_BIN)/blood-lean

$(CAP_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(CAP_BIN)/binders: $(wildcard bench/binders/*.blood)
$(CAP_BIN)/arena $(CAP_BIN)/binders: $(CAP_BASE)
	@sh $(SG)/build.sh $(@F) retention >&2

$(CAP_BIN)/lab-trial: $(CAP_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh retention >&2

$(CAP_BIN)/measure: $(RX_BENCH) $(CO)/paired.patch $(CO)/visit_pairs.blood $(CAP_DIR)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure retention >&2

$(CAP_BIN)/trial: $(CAP_BASE)
$(CAP_BIN)/count $(CAP_BIN)/trial: $(FR_BASE) $(CAP_DIR)/build.sh $(CAP_DIR)/retention.blood $(CAP_DIR)/owners.blood $(CAP_DIR)/runs.blood $(CAP_DIR)/entry.blood $(CAP_DIR)/trace.patch $(RL)/weigh_main.blood
	@bash $(CAP_DIR)/build.sh $(@F)

.PHONY: retention-owners
retention-owners: $(CAP_BIN)/count $(CAP_BIN)/trial congruent-inputs
	@bash $(CAP_DIR)/owners.sh capture

retention-proof:
	@bash $(CAP_DIR)/proof.sh

retention-trace: $(CAP_BIN)/count congruent-inputs
	@$(CAP_BIN)/count --wtn > $(CAP_BIN)/trace.json
	@jq -ce --slurpfile pin $(FR)/timing.json -f $(CAP_DIR)/report.jq $(CAP_BIN)/trace.json

retention-data: $(CAP_BIN)/measure
	@bash bench/reserve/run.sh verify retention | cmp - $(CAP_DIR)/effect.json
	@$(CAP_BIN)/measure kernel pool $(CAP_DIR)/kernel.json $(CAP_DIR)/repeat.json total | cmp - $(CAP_DIR)/wtn.json
	@bash $(CO)/pairs.sh retention | cmp - $(CAP_DIR)/pairs.json
	@bash $(CAP_DIR)/summary.sh | cmp - $(CAP_DIR)/summary.json

retention-check: retention-build $(CAP_BIN)/binders $(BIN) $(LAB) $(REF) $(EXPORT) corpus-checks congruent-inputs
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(CAP_DIR)/check.sh
	@bash $(CAP_DIR)/owners.sh verify

retention-sample: retention-build $(FR_BIN)/arena $(FR_BIN)/lab-trial $(SB)/lab-trial $(REF) $(EXPORT) congruent-inputs
	@if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi
	@set -eu; for sample in kernel repeat; do $(CAP_BIN)/measure kernel > $(CAP_BIN)/$$sample.json; done
	@$(CAP_BIN)/measure kernel pool $(CAP_BIN)/kernel.json $(CAP_BIN)/repeat.json total
	@$(CAP_BIN)/measure kernel pool $(CAP_BIN)/kernel.json $(CAP_BIN)/repeat.json pairs
	@bash bench/reserve/run.sh run retention

verify-retention: retention-data retention-check retention-proof frontier-pages
	@cd $(CAP_DIR) && shasum -a 256 -c -s sha256
