include bench/nested/Makefile
.DEFAULT_GOAL := apart

AP := bench/apart
AP_BIN := .build/apart
AP_BASE := $(NS_BASE) $(AP)/input.sha256 $(AP)/applied.sha256 $(AP)/verdict.patch $(AP)/apart.blood $(AP)/lab.sh
.PHONY: apart apart-check apart-coverage apart-audit apart-ci apart-kernel apart-proof apart-rebuild apart-stream apart-pages verify-apart
apart: $(AP_BIN)/arena $(AP_BIN)/blood-lean

$(AP_BIN)/arena: $(AP_BASE) $(filter-out bench/arena/build.sh,$(ROUND_DEPS)) $(SG)/build.sh
	@sh $(SG)/build.sh arena apart >&2

$(AP_BIN)/binders: $(AP_BASE) $(wildcard bench/binders/*.blood) $(SG)/build.sh
	@sh $(SG)/build.sh binders apart >&2

$(AP_BIN)/measure: $(RX_BENCH) $(AP)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure apart >&2

apart-rebuild: $(AP_BASE) $(SG)/build.sh $(RD)/profile.sh
	@set -eu; mkdir -p $(AP_BIN); tmp=$$(mktemp -d $(AP_BIN)/rebuild.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	sh $(SG)/build.sh arena apart >&2; cp $(AP_BIN)/arena "$$tmp/first"; \
	sh $(SG)/build.sh arena apart >&2; cmp "$$tmp/first" $(AP_BIN)/arena; shasum -a 256 $(AP_BIN)/arena

apart-ci: $(NS_BIN)/arena $(AP_BIN)/arena $(AP_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(AP_BIN)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(AP_BIN)/measure run ci "$$tmp"

apart-coverage: $(AP_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(AP_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(AP_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(AP_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(AP_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(AP_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

apart-stream: $(AP_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh apart

$(AP_BIN)/lab-trial: $(AP_BASE) $(RD)/Golden.ndjson.gz
	@sh $(AP)/lab.sh >&2

apart-kernel: $(SB)/lab-trial $(NS_BIN)/lab-trial $(AP_BIN)/lab-trial $(AP_BIN)/measure $(REF)
	@$(AP_BIN)/measure kernel

$(AP_BIN)/blood-lean: $(AP_BASE) $(AG_DEPS) $(PIPE)/graph.patch $(PIPE)/pages.blood $(PIPE)/pages.sha256 $(BU)/graph.patch $(BU)/pages.sha256 $(BU)/pages.blood $(NS)/graph.patch $(NS)/pages.sha256 $(NS)/pages.blood $(AP)/graph.patch $(AP)/pages.sha256 $(AP)/pages.blood
	@sh agent/build.sh blood-lean apart >&2

apart-check: apart apart-proof apart-audit apart-controls $(BIN) $(LAB) $(AP_BIN)/binders $(EXPORT) $(REF) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(RX)/pipe.sh apart
	@bash $(BU)/boundary.sh apart
	@bash $(BU)/transport.sh apart | cmp - $(AP)/transport.json
	@sh $(SG)/check.sh apart
	@sh agent/test.sh apart

.PHONY: apart-smoke
$(AP_BIN)/smoke: $(AP_BASE) $(SG)/build.sh
	@sh $(SG)/build.sh smoke apart >&2

apart-smoke: $(AP_BIN)/smoke $(RD)/Golden.ndjson.gz $(NS)/golden.json
	@set -eu; tmp=$$(mktemp -d $(AP_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(AP_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; \
	cmp "$$tmp/result" $(NS)/golden.json; cat "$$tmp/result"
	@bash $(AP)/controls.sh smoke

apart-proof:
	@lean -DwarningAsError=true $(AP)/Separation.lean

$(AP_BIN)/shadow: $(AP_BASE) $(SG)/build.sh $(AP)/audit.patch $(wildcard $(AP)/audit_*.blood)
	@sh $(SG)/build.sh shadow apart >&2

.PHONY: apart-controls apart-dist
apart-controls: $(AP_BIN)/arena $(AP_BIN)/shadow $(EXPORT) $(REF)
	@bash $(AP)/controls.sh | cmp - $(AP)/controls.json

apart-audit: $(AP_BIN)/shadow .build/arena-2027-01-01/sha256
	@bash $(AP)/audit.sh | cmp - $(AP)/audit.json

apart-pages: $(AP_BIN)/blood-lean $(AP_BIN)/measure
	@bash $(PIPE)/verify-pages.sh apart | cmp - $(AP)/wire.json
	@cat $(AP)/wire.json

verify-apart: apart-pages apart-proof apart-smoke verify-apart-linux
	@bash $(AP)/verify.sh
	@cd $(AP) && shasum -a 256 -c -s sha256

apart-dist: apart verify-apart
	@sh $(AP)/dist.sh

.PHONY: apart-linux apart-history verify-apart-linux apart-peers
apart-linux: $(RB)/compare
	@sh $(RX)/node.sh apart table

apart-history: $(RB)/compare
	@sh $(RX)/linux.sh apart --fetch
	@bash $(AP)/job.sh --fetch >/dev/null
	@KEY=history sh $(RX)/node.sh apart

apart-peers: $(RB)/compare
	@KEY=competitors sh $(RX)/node.sh apart

verify-apart-linux: $(RB)/compare verify-round-focus
	@sh $(RX)/linux.sh apart
