include bench/route/Makefile
.DEFAULT_GOAL := lens-check

LN := bench/lens
LN_BIN := .build/lens
LN_BASE := $(RT_BASE) $(LN)/build.sh $(LN)/input.sha256

$(LN_BIN)/probe: $(LN_BASE) $(LN)/applied.sha256 $(LN)/count.patch $(LN)/probe.blood $(LN)/work.blood $(LN)/driver.blood
	@sh $(LN)/build.sh probe >&2

$(LN_BIN)/clock: $(LN_BASE) $(LN)/clock.sha256 $(LN)/clock.blood $(LN)/process.blood $(LN)/time.blood
	@sh $(LN)/build.sh clock >&2

$(RT_BIN)/control: $(RT_BIN)/blood-lean
	@sh agent/build.sh control route >&2

.PHONY: lens-design lens-wtn lens-mathlib lens-clock lens-replay lens-check lens-pages lens-summary
lens-design:
	@set -e; mkdir -p $(LN_BIN); tmp=$$(mktemp $(LN_BIN)/plan.XXXXXXXX); trap 'rm -f "$$tmp"' EXIT; \
	lean -DwarningAsError=true $(LN)/Design.lean > "$$tmp"; \
	jq -se --slurpfile plan "$$tmp" '($$plan|length)==1 and all(.[].trials[];(.visits|map(.workers))==$$plan[0])' \
	    $(LN)/timing.json $(LN)/repeat.json >/dev/null

lens-wtn: $(LN_BIN)/probe
	@bash $(LN)/run.sh wtn | cmp - $(LN)/wtn.json
	@jq -c 'map({module,decls:.results[0].decls,nodes: [.results[].nodes]})' $(LN)/wtn.json

lens-mathlib: $(LN_BIN)/probe
	@bash $(LN)/run.sh mathlib | cmp - $(LN)/mathlib.json
	@jq -c 'map({module,decls:.results[0].decls,nodes: [.results[].nodes]})' $(LN)/mathlib.json

lens-clock: $(LN_BIN)/clock $(RT_BIN)/lab-trial $(REF)
	@shasum -a 256 -c -s $(LN)/wtn.sha256
	@$(LN_BIN)/clock

lens-replay: $(LN_BIN)/clock $(RT_BIN)/control
	@shasum -a 256 -c -s $(LN)/wtn.sha256
	@$(LN_BIN)/clock replay

lens-summary:
	@bash $(LN)/verify.sh
	@cat $(LN)/summary.json $(LN)/cli-summary.json

lens-pages: $(RT_BIN)/blood-lean
	@bash $(LN)/wire.sh | cmp - $(LN)/wire.json
	@$(RT_BIN)/blood-lean graph route-lens

lens-check: lens-design lens-wtn lens-pages $(LN_BIN)/clock $(RT_BIN)/control
	@bash $(LN)/verify.sh
	@bash $(LN)/wire.sh $(RT_BIN)/control | cmp - $(LN)/wire.json
	@bash $(LN)/test.sh
	@cd $(LN) && shasum -a 256 -c -s sha256
