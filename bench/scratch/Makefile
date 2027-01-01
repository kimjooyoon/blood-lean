include bench/round/Makefile

SG := bench/scratch
SB := .build/scratch
SG_BASE := $(SOURCES) $(KERNEL) $(BLOOD) $(SG)/growth.patch $(SG)/kernel.sha256
SG_BUILD := $(SG_BASE) $(SG)/build.sh
export KEY FILE
.PHONY: scratch-proof scratch-test scratch-check scratch-large scratch-run scratch-local scratch-kernel scratch-table scratch-node verify-scratch

$(SB)/arena: $(SG_BUILD) $(ROUND_DEPS)
	@sh $(SG)/build.sh arena >&2

$(SB)/audit: $(SG_BUILD) $(SG)/audit.blood $(SG)/test.blood
	@sh $(SG)/build.sh audit >&2

$(SB)/binders: $(SG_BUILD) $(wildcard bench/binders/*.blood)
	@sh $(SG)/build.sh binders >&2

$(SB)/measure: $(SG_BUILD) $(SG)/entry.blood $(SG)/measure.blood $(SG)/recheck.blood $(wildcard bench/arena/*.blood) $(RD)/compare.blood $(RD)/delta_ci.blood
	@sh $(SG)/build.sh measure >&2

$(SB)/lab-691 $(SB)/lab-695 $(SB)/lab-trial: $(SG_BASE) $(SG)/lab.sh $(RD)/Golden.ndjson.gz
	@sh $(SG)/lab.sh $(@F:lab-%=%) >&2

scratch-proof:
	@lean -DwarningAsError=true $(SG)/Growth.lean

scratch-test: $(SB)/audit scratch-proof
	@$(SB)/audit

scratch-check: scratch-test $(SB)/arena $(SB)/binders $(LAB) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@sh $(SG)/check.sh

scratch-large: $(SB)/arena replay-inputs
	@sh $(SG)/extra.sh

scratch-run: $(SB)/arena $(RB)/arena $(SB)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(SB)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(SB)/measure run ci "$$tmp"

scratch-local: $(SB)/arena $(RB)/arena $(SB)/measure
	@$(SB)/measure run wtn -

scratch-kernel: $(SB)/lab-691 $(SB)/lab-695 $(SB)/lab-trial $(SB)/measure $(REF)
	@$(SB)/measure kernel

scratch-table: $(SB)/measure
	@$(SB)/measure table "$${FILE:-$(SG)/ci.json}" "$${KEY:-all}"

scratch-node: $(SB)/measure
	@case "$${KEY:-root}" in graph) jq -c '.nodes | keys' $(SG)/graph.json ;; \
	graph/*) jq -ce --arg k "$${KEY#graph/}" '.nodes[$$k]' $(SG)/graph.json ;; \
	kernel) $(SB)/measure kernel "$${FILE:-$(SG)/kernel.json}" ;; \
	wtn) $(SB)/measure table "$${FILE:-$(SG)/wtn.json}" all ;; \
	*) $(SB)/measure table "$${FILE:-$(SG)/ci.json}" "$${KEY:-root}" ;; esac

verify-scratch: $(SB)/measure scratch-test
	@sh $(SG)/verify.sh
