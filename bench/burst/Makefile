include bench/fold/Makefile
.DEFAULT_GOAL := burst

BU := bench/burst
BU_BIN := .build/burst
BU_BASE := $(PIPE_BASE) $(BU)/input.sha256 $(BU)/applied.sha256 $(BU)/batch.patch $(BU)/fill.blood $(RD)/profile.sh $(SG)/lab.sh

.PHONY: burst burst-phases burst-rebuild burst-ci burst-kernel burst-coverage burst-smoke burst-check burst-stream burst-fifo burst-stdin burst-proof burst-pages verify-burst
burst: $(BU_BIN)/arena $(BU_BIN)/blood-lean

$(PIPE_BIN)/phase $(BU_BIN)/phase: $(BU_BASE) $(wildcard bench/arena/*.blood)
	@set -eu; mkdir -p $(@D); tmp=$$(mktemp -d $(@D)/phase.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	profile=$(notdir $(@D)); . $(SG)/profile.sh; apply_kernel "$$tmp"; \
	cp bench/arena/trace.blood bench/arena/layout.blood bench/arena/phases.blood "$$tmp/src/"; \
	kit=$$PWD/$(BLOOD); (cd "$$tmp" && "$$kit" build blood_lean.phases.main --release --opt 3 --lto off --offline -o bin >&2); mv "$$tmp/bin" $@

burst-phases: $(PIPE_BIN)/phase $(BU_BIN)/phase
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@bash $(BU)/phases.sh

burst-rebuild: $(BU_BASE) $(SG)/build.sh $(RD)/profile.sh
	@set -eu; mkdir -p $(BU_BIN); tmp=$$(mktemp -d $(BU_BIN)/rebuild.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	sh $(SG)/build.sh arena burst >&2; cp $(BU_BIN)/arena "$$tmp/first"; \
	sh $(SG)/build.sh arena burst >&2; cmp "$$tmp/first" $(BU_BIN)/arena; shasum -a 256 $(BU_BIN)/arena

burst-ci: $(FD_BIN)/arena $(BU_BIN)/arena $(BU_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(BU_BIN)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(BU_BIN)/measure run ci "$$tmp"

$(BU_BIN)/arena: $(BU_BASE) $(filter-out bench/arena/build.sh,$(ROUND_DEPS)) $(SG)/build.sh
	@sh $(SG)/build.sh arena burst >&2

$(BU_BIN)/binders: $(BU_BASE) $(wildcard bench/binders/*.blood) $(SG)/build.sh
	@sh $(SG)/build.sh binders burst >&2

$(BU_BIN)/measure: $(RX_BENCH) $(BU)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure burst >&2

burst-kernel: $(SB)/lab-trial $(FD_BIN)/lab-trial $(BU_BIN)/lab-trial $(BU_BIN)/measure $(REF)
	@$(BU_BIN)/measure kernel

$(BU_BIN)/lab-trial: $(BU_BASE) $(SG)/lab.sh $(RD)/Golden.ndjson.gz
	@sh $(SG)/lab.sh trial burst >&2

$(BU_BIN)/blood-lean: $(BU_BASE) $(AG_DEPS) $(PIPE)/graph.patch $(PIPE)/pages.blood $(PIPE)/pages.sha256 $(BU)/graph.patch $(BU)/pages.sha256 $(BU)/pages.blood
	@sh agent/build.sh blood-lean burst >&2

$(BU_BIN)/test: $(BU_BASE) $(BU)/test.blood $(ST)/audit.blood $(ST)/test.blood $(ST)/test_main.blood
	@set -eu; mkdir -p $(BU_BIN); tmp=$$(mktemp -d $(BU_BIN)/test.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	profile=burst; . $(SG)/profile.sh; apply_kernel "$$tmp"; \
	cp $(ST)/audit.blood "$$tmp/vendor/leaner/src/stream_audit.blood"; \
	cp $(ST)/test.blood "$$tmp/src/"; cp $(BU)/test.blood "$$tmp/src/split.blood"; \
	sed 's/audit_stream/audit_burst/' $(ST)/test_main.blood > "$$tmp/src/test_main.blood"; \
	kit=$$PWD/$(BLOOD); (cd "$$tmp" && "$$kit" build blood_lean.stream_test.main --release --opt 1 --offline -o bin >&2); mv "$$tmp/bin" $@

burst-smoke: $(BU_BIN)/test
	@set -eu; tmp=$$(mktemp -d $(BU_BIN)/cases.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	first=tests/fixtures/identity.ndjson; second=tests/fixtures/left.ndjson; \
	head -c 101 "$$first" > "$$tmp/cut"; \
	{ head -n 2 "$$second"; printf '%s\n' '{'; cat "$$second"; } > "$$tmp/invalid"; \
	$(BU_BIN)/test "$$first" "$$second" "$$tmp/cut" "$$tmp/invalid" > "$$tmp/result"; \
	cat "$$tmp/result"; cmp "$$tmp/result" $(BU)/audit.json

burst-proof:
	@lean -DwarningAsError=true $(BU)/Burst.lean
	@bash $(BU)/budget.sh

burst-coverage: $(BU_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(BU_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(BU_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(BU_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(BU_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(BU_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

burst-check: burst burst-smoke burst-proof burst-transport $(BIN) $(LAB) $(BU_BIN)/binders .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(RX)/pipe.sh burst
	@bash $(BU)/boundary.sh
	@sh $(SG)/check.sh burst
	@sh agent/test.sh burst

burst-stream: $(BU_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh burst

burst-fifo burst-stdin: $(RB)/compare $(PIPE_BIN)/arena $(BU_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare burst-trial $(@:burst-%=%)

burst-pages: $(BU_BIN)/blood-lean $(RB)/compare $(BU_BIN)/measure
	@set -eu; tmp=$$(mktemp $(BU_BIN)/wire.XXXXXXXX); trap 'rm "$$tmp"' EXIT; \
	bash $(PIPE)/verify-pages.sh burst > "$$tmp"; cmp "$$tmp" $(BU)/wire.json; cat "$$tmp"

.PHONY: burst-sample
burst-sample: $(BU_BASE) .build/arena-2027-01-01/sha256 verify-burst-linux
	@bash $(BU)/sample.sh

.PHONY: burst-transport burst-linux burst-history verify-burst-linux
burst-transport: $(BU_BIN)/arena $(EXPORT) $(REF)
	@set -eu; tmp=$$(mktemp $(BU_BIN)/report.XXXXXXXX); trap 'rm "$$tmp"' EXIT; \
	bash $(BU)/transport.sh > "$$tmp"; cmp "$$tmp" $(BU)/transport.json; cat "$$tmp"

burst-linux: $(RB)/compare
	@sh $(RX)/node.sh burst table

burst-history: $(RB)/compare
	@sh $(RX)/linux.sh burst --fetch
	@KEY=history sh $(RX)/node.sh burst

verify-burst-linux: $(RB)/compare verify-round-focus
	@sh $(RX)/linux.sh burst

verify-burst: $(RB)/compare burst-smoke burst-proof burst-pages verify-burst-linux
	@bash $(BU)/verify.sh
	@cd $(BU) && shasum -a 256 -c -s sha256
