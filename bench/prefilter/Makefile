include bench/compose/Makefile
.DEFAULT_GOAL := prefilter-build
PF := bench/prefilter
PF_BIN := .build/prefilter
PF_BASE := $(CO_BASE) $(PF)/input.sha256 $(PF)/applied.sha256 $(PF)/arms.patch $(SG)/profile.sh

.PHONY: prefilter-build prefilter-count prefilter-run verify-prefilter
prefilter-build: $(PF_BIN)/arena $(PF_BIN)/smoke $(PF_BIN)/measure

$(PF_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(PF_BIN)/binders: $(wildcard bench/binders/*.blood)
$(PF_BIN)/arena $(PF_BIN)/smoke $(PF_BIN)/binders: $(PF_BASE)
	@sh $(SG)/build.sh $(@F) prefilter >&2

$(PF_BIN)/measure: $(RX_BENCH) $(PF)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure prefilter >&2

prefilter-count: $(PF_BASE) $(PF)/probe.blood $(PF)/count.patch $(RL)/weigh.blood $(RL)/weigh_main.blood .build/arena-2027-01-01/sha256
	@bash $(PF)/count.sh --build
	@bash $(PF)/count.sh | cmp - $(PF)/counts.json
	@cat $(PF)/counts.json

prefilter-run: prefilter-build $(CO_BIN)/arena $(EXPORT) .build/arena-2027-01-01/sha256
	@bash $(PF)/run.sh run

verify-prefilter: prefilter-build $(PF_BIN)/binders $(CO_BIN)/arena $(EXPORT) $(REF) $(LAB) $(BIN) .build/arena-2027-01-01/sha256
	@cd $(PF) && shasum -a 256 -c -s sha256
	@bash $(PF)/run.sh verify | cmp - $(PF)/effect.json
	@bash $(CO)/replay.sh prefilter | cmp - $(CO)/replay.json
	@bash $(CO)/test.sh full prefilter | cmp - $(CO)/test.json
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@sh $(SG)/check.sh prefilter
	@$(MAKE) -s -f $(PF)/Makefile prefilter-count >/dev/null
	@set -eu; tmp=$$(mktemp -d $(PF_BIN)/check.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	for m in Chain Budget; do \
	    $(PF_BIN)/smoke branches .build/wtn/$$m.ndjson --serial > "$$tmp/actual"; \
	    jq -c --arg m "$$m" '.cases[]|select(.name==$$m)|del(.name,.sha256)' $(CO)/audit.json | cmp - "$$tmp/actual"; \
	done
