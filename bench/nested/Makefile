include bench/burst/Makefile
.DEFAULT_GOAL := nested

NS := bench/nested
NS_BIN := .build/nested
NS_BASE := $(BU_BASE) $(NS)/input.sha256 $(NS)/applied.sha256 $(NS)/cases.patch $(NS)/nested.blood $(NS)/lab.sh
.PHONY: nested nested-check nested-coverage nested-audit nested-ci nested-kernel nested-proof nested-rebuild nested-stream nested-pages verify-nested
nested: $(NS_BIN)/arena $(NS_BIN)/blood-lean

$(NS_BIN)/arena: $(NS_BASE) $(filter-out bench/arena/build.sh,$(ROUND_DEPS)) $(SG)/build.sh
	@sh $(SG)/build.sh arena nested >&2

$(NS_BIN)/binders: $(NS_BASE) $(wildcard bench/binders/*.blood) $(SG)/build.sh
	@sh $(SG)/build.sh binders nested >&2

$(NS_BIN)/measure: $(RX_BENCH) $(NS)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure nested >&2

nested-rebuild: $(NS_BASE) $(SG)/build.sh $(RD)/profile.sh
	@set -eu; mkdir -p $(NS_BIN); tmp=$$(mktemp -d $(NS_BIN)/rebuild.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	sh $(SG)/build.sh arena nested >&2; cp $(NS_BIN)/arena "$$tmp/first"; \
	sh $(SG)/build.sh arena nested >&2; cmp "$$tmp/first" $(NS_BIN)/arena; shasum -a 256 $(NS_BIN)/arena

nested-ci: $(BU_BIN)/arena $(NS_BIN)/arena $(NS_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(NS_BIN)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(NS_BIN)/measure run ci "$$tmp"

nested-coverage: $(NS_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(NS_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(NS_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(NS_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(NS_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(NS_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

nested-stream: $(NS_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh nested

$(NS_BIN)/lab-trial: $(NS_BASE) $(RD)/Golden.ndjson.gz
	@sh $(NS)/lab.sh >&2

nested-kernel: $(SB)/lab-trial $(BU_BIN)/lab-trial $(NS_BIN)/lab-trial $(NS_BIN)/measure $(REF)
	@$(NS_BIN)/measure kernel

$(NS_BIN)/blood-lean: $(NS_BASE) $(AG_DEPS) $(PIPE)/graph.patch $(PIPE)/pages.blood $(PIPE)/pages.sha256 $(BU)/graph.patch $(BU)/pages.sha256 $(BU)/pages.blood $(NS)/graph.patch $(NS)/pages.sha256 $(NS)/pages.blood
	@sh agent/build.sh blood-lean nested >&2

nested-check: nested nested-proof $(BIN) $(LAB) $(NS_BIN)/binders $(EXPORT) $(REF) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(RX)/pipe.sh nested
	@bash $(BU)/boundary.sh nested
	@bash $(BU)/transport.sh nested | cmp - $(NS)/transport.json
	@sh $(SG)/check.sh nested
	@sh agent/test.sh nested

.PHONY: nested-smoke
$(NS_BIN)/smoke: $(NS_BASE) $(SG)/build.sh
	@sh $(SG)/build.sh smoke nested >&2

nested-smoke: $(NS_BIN)/smoke $(RD)/Golden.ndjson.gz $(NS)/golden.json
	@set -eu; tmp=$$(mktemp -d $(NS_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(NS_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; \
	cmp "$$tmp/result" $(NS)/golden.json; cat "$$tmp/result"

nested-proof:
	@lean -DwarningAsError=true $(NS)/Selection.lean

nested-audit: $(NS_BIN)/lab-trial .build/arena-2027-01-01/sha256
	@bash $(NS)/audit.sh

nested-pages: $(NS_BIN)/blood-lean $(NS_BIN)/measure
	@bash $(PIPE)/verify-pages.sh nested | cmp - $(NS)/wire.json
	@cat $(NS)/wire.json

verify-nested: nested-pages nested-proof nested-smoke verify-nested-linux
	@bash $(NS)/verify.sh
	@cd $(NS) && shasum -a 256 -c -s sha256

.PHONY: nested-dist
nested-dist: nested verify-nested
	@sh $(NS)/dist.sh

.PHONY: nested-linux nested-history verify-nested-linux nested-peers
nested-linux: $(RB)/compare
	@sh $(RX)/node.sh nested table

nested-history: $(RB)/compare
	@sh $(RX)/linux.sh nested --fetch
	@bash $(NS)/job.sh --fetch >/dev/null
	@KEY=history sh $(RX)/node.sh nested

nested-peers: $(RB)/compare
	@KEY=competitors sh $(RX)/node.sh nested

verify-nested-linux: $(RB)/compare verify-round-focus
	@sh $(RX)/linux.sh nested
