include bench/apart/Makefile
.DEFAULT_GOAL := route

RT := bench/route
RT_BIN := .build/route
RT_BASE := $(AP_BASE) $(RT)/input.sha256 $(RT)/applied.sha256 $(RT)/cases.patch $(RT)/route.blood $(RT)/demand.blood $(RT)/fields.blood
.PHONY: route route-check route-coverage route-audit route-ci route-kernel route-proof route-rebuild route-stream verify-route
route: $(RT_BIN)/arena $(RT_BIN)/lab-trial

$(RT_BIN)/arena: $(RT_BASE) $(filter-out bench/arena/build.sh,$(ROUND_DEPS)) $(SG)/build.sh
	@sh $(SG)/build.sh arena route >&2

$(RT_BIN)/binders: $(RT_BASE) $(wildcard bench/binders/*.blood) $(SG)/build.sh
	@sh $(SG)/build.sh binders route >&2

$(RT_BIN)/measure: $(RX_BENCH) $(RT)/controls.sha256 $(SG)/build.sh
	@sh $(SG)/build.sh measure route >&2

route-rebuild: $(RT_BASE) $(SG)/build.sh $(RD)/profile.sh
	@set -eu; mkdir -p $(RT_BIN); tmp=$$(mktemp -d $(RT_BIN)/rebuild.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	sh $(SG)/build.sh arena route >&2; cp $(RT_BIN)/arena "$$tmp/first"; \
	sh $(SG)/build.sh arena route >&2; cmp "$$tmp/first" $(RT_BIN)/arena; shasum -a 256 $(RT_BIN)/arena

route-ci: $(AP_BIN)/arena $(RT_BIN)/arena $(RT_BIN)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(RT_BIN)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(RT_BIN)/measure run ci "$$tmp"

route-coverage: $(RT_BIN)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(RT_BIN)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(RT_BIN)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(RT_BIN)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(RT_BIN)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(RT_BIN)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

.PHONY: route-mathlib
route-mathlib: $(RB)/compare $(AP_BIN)/arena $(RT_BIN)/arena
	@if ! test -f .build/arena-library/good/mathlib.ndjson.zst; then sh bench/arena/library.sh --prepare mathlib >&2; fi
	@$(RB)/compare mathlib-trial route

route-stream: $(RT_BIN)/arena replay-inputs
	@bash $(RX)/stream.sh route

$(RT_BIN)/lab-trial: $(RT_BASE) $(RD)/Golden.ndjson.gz
	@sh $(AP)/lab.sh route >&2

route-kernel: $(SB)/lab-trial $(AP_BIN)/lab-trial $(RT_BIN)/lab-trial $(RT_BIN)/measure $(REF)
	@$(RT_BIN)/measure kernel

$(RT_BIN)/shadow: $(RT_BASE) $(SG)/build.sh $(AP)/audit.patch $(wildcard $(AP)/audit_*.blood)
	@sh $(SG)/build.sh shadow route >&2

route-proof:
	@lean -DwarningAsError=true $(RT)/Selector.lean

route-audit: $(RT_BIN)/lab-trial .build/arena-2027-01-01/sha256
	@bash $(RT)/audit.sh | cmp - $(RT)/audit.json

route-check: route route-proof route-audit $(RT_BIN)/smoke $(RT_BIN)/shadow $(RT_BIN)/binders $(BIN) $(LAB) $(EXPORT) $(REF)
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@bash $(RT)/test.sh full | cmp - $(RT)/test.json
	@bash $(AP)/audit.sh route | cmp - $(AP)/audit.json
	@bash $(AP)/controls.sh full route | cmp - $(RT)/controls.json
	@bash $(RX)/pipe.sh route
	@bash $(BU)/boundary.sh route
	@bash $(BU)/transport.sh route | cmp - $(RT)/transport.json
	@sh $(SG)/check.sh route

verify-route: route-proof route-smoke route-pages verify-route-linux $(RT_BIN)/measure
	@bash $(RT)/verify.sh
	@bash $(RT)/check-score.sh
	@sh $(FD)/verify-mathlib.sh route
	@cd $(RT) && shasum -a 256 -c -s sha256

.PHONY: route-smoke
$(RT_BIN)/smoke: $(RT_BASE) $(SG)/build.sh
	@sh $(SG)/build.sh smoke route >&2

route-smoke: $(RT_BIN)/smoke $(RD)/Golden.ndjson.gz $(RT)/golden.json
	@set -eu; tmp=$$(mktemp -d $(RT_BIN)/gold.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	gzip -dc $(RD)/Golden.ndjson.gz > "$$tmp/input"; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$tmp/input" | shasum -a 256 -c -s; \
	$(RT_BIN)/smoke branches "$$tmp/input" --serial > "$$tmp/result"; \
	cmp "$$tmp/result" $(RT)/golden.json; cat "$$tmp/result"
	@bash $(AP)/controls.sh smoke route
	@bash $(RT)/test.sh smoke | cmp - $(RT)/test.json

LENS_AGENT := bench/lens/agent.sha256 bench/lens/agent.patch bench/lens/slots.patch bench/lens/replay.blood
$(RT_BIN)/blood-lean: $(LENS_AGENT) $(RT_BASE) $(RT)/graph.patch $(RT)/pages.sha256 $(RT)/pages.blood $(AG_DEPS) $(PIPE)/graph.patch $(PIPE)/pages.blood $(PIPE)/pages.sha256 $(BU)/graph.patch $(BU)/pages.sha256 $(BU)/pages.blood $(NS)/graph.patch $(NS)/pages.sha256 $(NS)/pages.blood $(AP)/graph.patch $(AP)/pages.sha256 $(AP)/pages.blood
	@sh agent/build.sh blood-lean route >&2

.PHONY: route-pages route-dist
route-pages: $(RT_BIN)/blood-lean $(RT_BIN)/measure $(RB)/compare
	@bash $(PIPE)/verify-pages.sh route | cmp - $(RT)/wire.json
	@cat $(RT)/wire.json

route-dist: route verify-route
	@sh $(RT)/dist.sh

.PHONY: route-linux route-history verify-route-linux route-peers
route-linux: $(RB)/compare
	@sh $(RX)/node.sh route table

route-history: $(RB)/compare
	@sh $(RX)/linux.sh route --fetch
	@bash $(RT)/job.sh --fetch >/dev/null
	@KEY=history sh $(RX)/node.sh route

route-peers: $(RB)/compare
	@KEY=competitors sh $(RX)/node.sh route

verify-route-linux: $(RB)/compare verify-round-focus
	@sh $(RX)/linux.sh route
