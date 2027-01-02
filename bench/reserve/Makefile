include bench/fields/Makefile
.DEFAULT_GOAL := reserve-build
RS := bench/reserve
RS_BIN := .build/reserve
RS_BASE := $(FS_BASE) $(RS)/input.sha256 $(RS)/applied.sha256 $(RS)/cap.patch $(SG)/profile.sh
.PHONY: reserve-build reserve-sample reserve-mathlib reserve-check verify-reserve
reserve-build: $(RS_BIN)/arena $(RS_BIN)/measure $(RS_BIN)/lab-trial

$(RS_BIN)/arena: $(WS)/profile.sha256 $(WS)/profile.patch $(filter-out bench/arena/build.sh,$(ROUND_DEPS))
$(RS_BIN)/binders: $(wildcard bench/binders/*.blood)
$(RS_BIN)/arena $(RS_BIN)/smoke $(RS_BIN)/binders: $(RS_BASE)
	@sh $(SG)/build.sh $(@F) reserve >&2

$(RS_BIN)/measure: $(RX_BENCH) $(CO)/paired.patch $(CO)/visit_pairs.blood $(RS)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure reserve >&2

$(RS_BIN)/lab-trial: $(RS_BASE) $(RD)/Golden.ndjson.gz $(AP)/lab.sh
	@sh $(AP)/lab.sh reserve >&2

reserve-sample: reserve-build $(FS_BIN)/arena $(FS_BIN)/lab-trial $(SB)/lab-trial $(REF) $(EXPORT) .build/arena-2027-01-01/sha256
	@bash $(RS)/run.sh run
	@$(RS_BIN)/measure kernel

reserve-mathlib: $(RB)/compare $(FS_BIN)/arena $(RS_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial reserve

reserve-check: reserve-build $(RS_BIN)/smoke $(RS_BIN)/binders $(BIN) $(LAB) $(EXPORT) $(REF) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(FS)/test.sh full reserve | cmp - $(FS)/test.json
	@bash $(CO)/test.sh full reserve | cmp - $(CO)/test.json
	@bash $(CO)/replay.sh reserve | cmp - $(FS)/replay.json
	@sh $(SG)/check.sh reserve
	@set -eu; tmp=$$(mktemp -d $(RS_BIN)/audit.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	for m in Chain Budget; do \
	    $(RS_BIN)/lab-trial branches .build/wtn/$$m.ndjson --serial > "$$tmp/a"; \
	    jq -c --arg m "$$m" '.cases[]|select(.name==$$m)|del(.name,.sha256)' $(FS)/audit.json | cmp - "$$tmp/a"; \
	done

verify-reserve: $(RB)/compare $(RS_BIN)/measure
	@bash $(RS)/run.sh verify | cmp - $(RS)/effect.json
	@$(RS_BIN)/measure kernel pool $(RS)/kernel.json $(RS)/repeat.json total | cmp - $(RS)/wtn.json
	@bash $(CO)/pairs.sh reserve | cmp - $(RS)/pairs.json
	@bash $(RL)/library.sh reserve | cmp - $(RS)/library.json
	@sh $(FD)/verify-mathlib.sh reserve
	@bash $(RS)/summary.sh | cmp - $(RS)/summary.json
	@cd $(RS) && shasum -a 256 -c -s sha256
