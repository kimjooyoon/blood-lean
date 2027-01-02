include bench/round/Makefile

SG := bench/scratch
TRIAL ?= scratch
SP := $(if $(filter agent,$(TRIAL)),agent,bench/$(TRIAL))
SB := .build/$(TRIAL)
SG_BASE := $(SOURCES) $(KERNEL) $(BLOOD) $(SG)/profile.sh $(SP)/kernel.sha256 $(SG)/growth.patch $(TRIAL_DEPS)
SG_BUILD := $(SG_BASE) $(SG)/build.sh
export KEY FILE
.PHONY: $(TRIAL)-proof $(TRIAL)-test $(TRIAL)-check $(TRIAL)-large $(TRIAL)-run $(TRIAL)-local $(TRIAL)-kernel $(TRIAL)-table $(TRIAL)-node verify-$(TRIAL)

$(SB)/arena: $(SG_BUILD) $(ROUND_DEPS)
	@sh $(SG)/build.sh arena $(TRIAL) >&2

$(SB)/audit: $(SG_BUILD) $(SG)/audit.blood $(SP)/test.blood
	@sh $(SG)/build.sh audit $(TRIAL) >&2

$(SB)/binders: $(SG_BUILD) $(wildcard bench/binders/*.blood)
	@sh $(SG)/build.sh binders $(TRIAL) >&2

$(SB)/measure: $(SG_BUILD) $(SP)/trial_profile.blood $(SG)/entry.blood $(SG)/measure.blood $(SG)/recheck.blood $(wildcard bench/arena/*.blood) $(RD)/compare.blood $(RD)/delta_ci.blood
	@sh $(SG)/build.sh measure $(TRIAL) >&2

.build/scratch/lab-691 .build/scratch/lab-695: $(SOURCES) $(KERNEL) $(BLOOD) $(SG)/lab.sh $(SG)/profile.sh $(SG)/kernel.sha256 $(RD)/Golden.ndjson.gz
	@sh $(SG)/lab.sh $(@F:lab-%=%) >&2

$(SB)/lab-trial: $(SG_BASE) $(SG)/lab.sh $(RD)/Golden.ndjson.gz
	@sh $(SG)/lab.sh trial $(TRIAL) >&2

$(TRIAL)-proof:
	@lean -DwarningAsError=true $(SG)/Growth.lean

$(TRIAL)-test: $(SB)/audit $(TRIAL)-proof
	@$(SB)/audit

$(TRIAL)-check: $(TRIAL)-test $(SB)/arena $(SB)/binders $(LAB) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@sh $(SG)/check.sh $(TRIAL)

$(TRIAL)-large: $(SB)/arena replay-inputs
	@sh $(SG)/extra.sh $(TRIAL)

$(TRIAL)-run: $(SB)/arena $(RB)/arena-695 $(SB)/measure $(EXPORT) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(SB)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	for key in perf/grind-ring-5 perf/unit-like-eta-fail; do sh bench/arena/replay-input.sh "$$key" "$$tmp" >&2; done; \
	$(SB)/measure run ci "$$tmp"

$(TRIAL)-local: $(SB)/arena $(RB)/arena-695 $(SB)/measure
	@$(SB)/measure run wtn -

$(TRIAL)-kernel: .build/scratch/lab-691 .build/scratch/lab-695 $(SB)/lab-trial $(SB)/measure $(REF)
	@$(SB)/measure kernel

$(TRIAL)-table: $(SB)/measure
	@$(SB)/measure table "$${FILE:-$(SP)/ci.json}" "$${KEY:-all}"

$(TRIAL)-node: $(SB)/measure
	@case "$${KEY:-root}" in graph) jq -c '.nodes | keys' $(SP)/graph.json ;; \
	graph/*) jq -ce --arg k "$${KEY#graph/}" '.nodes[$$k]' $(SP)/graph.json ;; \
	kernel/*) $(SB)/measure kernel "$${FILE:-$(SP)/kernel.json}" "$${KEY#kernel/}" ;; \
	extras/*) $(SB)/measure table "$${FILE:-$(SP)/extras.json}" "$${KEY#extras/}" ;; \
	kernel) $(SB)/measure kernel "$${FILE:-$(SP)/kernel.json}" ;; \
	wtn) $(SB)/measure table "$${FILE:-$(SP)/wtn.json}" all ;; \
	*) $(SB)/measure table "$${FILE:-$(SP)/ci.json}" "$${KEY:-root}" ;; esac

verify-$(TRIAL): $(SB)/measure $(TRIAL)-test
	@sh $(SG)/verify.sh $(TRIAL)
