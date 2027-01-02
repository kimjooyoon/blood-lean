include bench/redex/Makefile
.DEFAULT_GOAL := fold-node

FD := bench/fold
FD_BIN := .build/fold
FD_BASE := $(RX_BASE) $(FD)/input.sha256 $(FD)/applied.sha256 $(FD)/congruence.patch $(FD)/fold.blood
FD_BENCH := $(RX_BENCH) $(FD)/controls.sha256 $(FD)/impact.blood $(FD)/impact.patch

.PHONY: fold fold-entry fold-certify fold-coverage fold-proof fold-check fold-ci fold-stream fold-kernel fold-tools fold-test fold-results fold-node verify-fold
fold: $(FD_BIN)/blood-lean $(FD_BIN)/arena

$(FD_BIN)/blood-lean: $(FD_BASE) $(AG_DEPS)
	@sh agent/build.sh blood-lean fold >&2

$(FD_BIN)/arena: $(FD_BASE) $(filter-out bench/arena/build.sh,$(ROUND_DEPS)) $(SG)/build.sh
	@sh $(SG)/build.sh arena fold >&2

$(FD_BIN)/binders: $(FD_BASE) $(wildcard bench/binders/*.blood) $(SG)/build.sh
	@sh $(SG)/build.sh binders fold >&2

$(FD_BIN)/lab-trial: $(FD_BASE) $(SG)/lab.sh $(RD)/Golden.ndjson.gz
	@sh $(SG)/lab.sh trial fold >&2

$(FD_BIN)/measure: $(FD_BENCH)
	@sh $(SG)/build.sh measure fold >&2

$(FD_BIN)/audit: $(FD_BASE) $(SG)/build.sh $(FD)/test.blood $(FD)/collisions.blood $(RX)/collisions.blood $(SG)/audit.blood
	@sh $(SG)/build.sh audit fold >&2

fold-proof: redex-proof
	@lean -DwarningAsError=true $(FD)/Spine.lean

.PHONY: fold-smoke
fold-smoke: $(FD_BIN)/audit
	@set -eu; tmp=$$(mktemp $(FD_BIN)/audit.XXXXXXXX); trap 'rm "$$tmp"' EXIT; \
	$(FD_BIN)/audit > "$$tmp"; cmp "$$tmp" $(FD)/audit.json; cat "$$tmp"

fold-test: fold-smoke fold-proof

fold-tools: $(FD_BIN)/blood-lean $(BIN)
	@sh agent/test.sh fold

fold-check: $(FD_BIN)/arena $(FD_BIN)/binders $(LAB) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(RX)/pipe.sh fold
	@sh $(SG)/check.sh fold

fold-coverage: $(FD_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(FD_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(FD_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(FD_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(FD_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(FD_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

fold-kernel: $(SB)/lab-trial $(RX_BIN)/lab-trial $(FD_BIN)/lab-trial $(FD_BIN)/measure $(REF)
	@$(FD_BIN)/measure kernel

fold-ci: $(RX_BIN)/arena $(FD_BIN)/arena $(FD_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(FD_BIN)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(FD_BIN)/measure run ci "$$tmp"

fold-stream: $(FD_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh fold

fold-results: fold-coverage fold-test fold-tools fold-check

fold-entry:
	@sh bench/arena/entry.sh pgo

fold-certify: fold-coverage fold-proof $(FD_BIN)/audit $(FD_BIN)/arena $(FD_BIN)/binders $(FD_BIN)/blood-lean $(LAB) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(RX)/pipe.sh fold
	@sh $(RX)/checks.sh fold

.PHONY: fold-linux fold-history fold-local verify-fold-linux
fold-linux: $(RB)/compare
	@sh bench/redex/node.sh fold table

fold-history: $(RB)/compare
	@sh bench/redex/linux.sh fold --fetch

verify-fold-linux: $(RB)/compare verify-round-focus
	@sh bench/redex/linux.sh fold

fold-local: $(FD_BIN)/arena $(RB)/compare $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(FD_BIN)/focus.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	sh bench/redex/node.sh fold local "$tmp"

FD_AGENT := $(filter mathlib history linux linux/% focus/% cost/%,$(KEY))
FD_MEASURE := $(filter-out pipe mathlib/raw root graph/% competitors peer/% limit/% cpu labels,$(KEY))
fold-node: $(if $(FD_AGENT),$(RB)/compare,$(if $(FD_MEASURE),$(FD_BIN)/measure))
	@sh bench/redex/node.sh fold

verify-fold: $(FD_BIN)/measure fold-proof $(FD_BIN)/audit $(RB)/compare
	@sh $(RX)/verify.sh fold
	@sh $(FD)/impact.sh
	@sh $(FD)/verify-mathlib.sh

PIPE := bench/pipe
PIPE_BIN := .build/pipe
PIPE_BASE := $(FD_BASE) $(PIPE)/input.sha256 $(PIPE)/applied.sha256 $(PIPE)/stat.patch $(PIPE)/size.blood
.PHONY: fold-mathlib pipe pipe-smoke pipe-check

fold-mathlib: $(RB)/compare $(RX_BIN)/arena $(FD_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial

pipe: $(PIPE_BIN)/arena $(PIPE_BIN)/blood-lean

$(PIPE_BIN)/blood-lean: $(PIPE_BASE) $(AG_DEPS) $(PIPE)/graph.patch $(PIPE)/pages.blood $(PIPE)/pages.sha256
	@sh agent/build.sh blood-lean pipe >&2

$(PIPE_BIN)/arena: $(PIPE_BASE) $(filter-out bench/arena/build.sh,$(ROUND_DEPS)) $(SG)/build.sh
	@sh $(SG)/build.sh arena pipe >&2

$(PIPE_BIN)/descriptor: $(PIPE_BASE) $(PIPE)/test.blood $(SG)/build.sh
	@sh $(SG)/build.sh descriptor pipe >&2

pipe-smoke: $(PIPE_BIN)/descriptor
	@bash $(PIPE)/descriptor.sh
	@cd $(PIPE) && shasum -a 256 -c -s sha256

$(PIPE_BIN)/binders: $(PIPE_BASE) $(wildcard bench/binders/*.blood) $(SG)/build.sh
	@sh $(SG)/build.sh binders pipe >&2

pipe-check: pipe pipe-smoke pipe-pages $(BIN) $(LAB) $(PIPE_BIN)/binders .build/arena-2027-01-01/sha256
	@bash $(RX)/pipe.sh pipe
	@sh agent/test.sh pipe
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@sh $(SG)/check.sh pipe

.PHONY: pipe-pages pipe-replay
pipe-pages: $(PIPE_BIN)/blood-lean $(FD_BIN)/measure $(RB)/compare
	@set -eu; tmp=$$(mktemp $(PIPE_BIN)/wire.XXXXXXXX); trap 'rm "$$tmp"' EXIT; \
	bash $(PIPE)/verify-pages.sh > "$$tmp"; cmp "$$tmp" $(PIPE)/wire.json; cat "$$tmp"

pipe-replay: pipe pipe-smoke $(BIN) $(LAB) $(PIPE_BIN)/binders .build/arena-2027-01-01/sha256 replay-inputs
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(PIPE)/check.sh
