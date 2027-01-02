.DEFAULT_GOAL := agent
TRIAL := agent
TRIAL_DEPS := agent/stack.sha256 agent/applied.sha256 agent/kernel.patch agent/fusion.patch bench/packed/lanes.patch bench/dispatch/cycle.patch bench/stride/work.patch bench/rows/slots.patch
include bench/scratch/Makefile

AG_DEPS := $(SG_BASE) agent/build.sh agent/transfers.blood agent/wire.patch agent/wire.sha256
.PHONY: agent agent-tools agent-coverage agent-keys agent-extras agent-entry agent-transfers agent-public agent-result
agent: $(SB)/blood-lean

$(SB)/blood-lean: $(AG_DEPS)
	@sh agent/build.sh blood-lean >&2

$(SB)/probe: $(AG_DEPS) agent/entry.blood agent/probe.blood agent/batch.blood
	@sh agent/build.sh probe >&2

$(SB)/audit: agent/collisions.blood
agent-proof: agent-keys
agent-keys:
	@for proof in bench/packed/Lanes.lean bench/stride/Stride.lean bench/rows/Keys.lean agent/Pack.lean agent/Fusion.lean agent/Projection.lean; do lean -DwarningAsError=true "$$proof" || exit 1; done

agent-tools: agent $(BIN)
	@sh agent/test.sh

agent-check: agent-tools agent-coverage agent-counts agent-batch-check
agent-coverage: $(SB)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(SB)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(SB)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(SB)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(SB)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(SB)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

agent-extras: $(SB)/arena $(RB)/arena-695 $(SB)/measure replay-inputs
	@set -eu; tmp=$$(mktemp -d $(SB)/extra.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(SB)/measure run extras "$$tmp"

agent-entry:
	@sh bench/arena/entry.sh agent

agent-transfers: $(EXPORT)
agent-public agent-transfers: $(SB)/probe $(REF) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(SB)/results.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(SB)/probe $(if $(filter agent-public,$@),public,all) "$$tmp"

.PHONY: agent-public-report
agent-public-report: $(SB)/probe $(REF) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(SB)/public.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(SB)/probe public "$$tmp" > "$$tmp/runs"; \
	jq -ce --arg key public --slurpfile pins tests/fixtures/semantics.json -f agent/result.jq "$$tmp/runs" > "$$tmp/report"; \
	$(SB)/probe batch-public "$$tmp" > "$$tmp/batch"; \
	jq -ce --slurpfile runs "$$tmp/runs" -f agent/batch.jq "$$tmp/batch" > "$$tmp/cost"; \
	jq -sce '{scope:"public",transfers:.[0],batch:.[1]}' "$$tmp/report" "$$tmp/cost"

agent-result:
	@jq -ce --arg key "$${KEY:-all}" --slurpfile pins tests/fixtures/semantics.json -f agent/result.jq "$${FILE:-agent/transfers.json}"

.PHONY: agent-report
agent-report: $(SB)/measure $(SB)/split
	@sh agent/report.sh
	@$(MAKE) -s -f agent/Makefile agent-delta | jq -e '.arena.pr==[691,695] and .pull_request.pr==[695,696] and .pull_request.mathlib==false and .resubmit.mathlib==false and .resubmit.matched==51 and .local.wtn_kernel.runs==112 and .local.wtn_pooled.runs==224 and .local.transfers.cells==83318' >/dev/null

verify-agent: agent-report

.PHONY: agent-pool agent-delta
agent-pool: $(SB)/measure
	@$(SB)/measure kernel pool agent/kernel.json "$${FILE:-agent/repeat.json}" "$${KEY:-total}"

agent-delta: $(SB)/measure $(RB)/compare
	@set -eu; tmp=$$(mktemp -d $(SB)/delta.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(RB)/compare pr-table 695 696 bench/round/pr.json "" > "$$tmp/pr"; cmp "$$tmp/pr" bench/round/pr.tsv; \
	$(RB)/compare pr-table 696@e642869f50d8 696 bench/round/resubmit.json "" > "$$tmp/resubmit"; cmp "$$tmp/resubmit" bench/round/resubmit.tsv; \
	$(SB)/measure kernel agent/kernel.json total > "$$tmp/total"; \
	$(SB)/measure kernel pool agent/kernel.json agent/repeat.json total > "$$tmp/pool"; \
	jq -ce --arg key total --slurpfile pins tests/fixtures/semantics.json -f agent/result.jq agent/transfers.json > "$$tmp/grid"; \
	jq -ce --slurpfile runs agent/transfers.json -f agent/batch.jq agent/batch.json > "$$tmp/wire"; \
	jq -sce -f agent/delta.jq "$$tmp/total" bench/round/merged.json bench/arena/published.json agent/extras.json agent/kernel.json "$$tmp/grid" "$$tmp/wire" "$$tmp/pool" bench/round/pr.json agent/ci.json bench/round/resubmit.json bench/admission/ci.json

.PHONY: agent-counts agent-counts-public agent-counts-mathlib agent-stats agent-batch agent-batch-public agent-batch-check

$(SB)/counts: $(SG_BASE) agent/build.sh agent/observe.patch agent/count_main.blood agent/count_cli.blood agent/counts.blood
	@sh agent/build.sh counts >&2

agent-counts-public: $(SB)/counts
	@sh agent/count.sh golden

agent-counts: agent-counts-public $(EXPORT)
	@for module in Chain Budget; do sh agent/count.sh "$$module" || exit 1; done

agent-counts-mathlib: $(SB)/counts
	@sh agent/count.sh mathlib

agent-stats:
	@jq -ce --arg key "$${KEY:-mathlib}" -f agent/counts.jq agent/counts.json

agent-batch: $(EXPORT)
agent-batch-public agent-batch: $(SB)/probe corpus-checks
	@set -eu; tmp=$$(mktemp -d $(SB)/batch.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(SB)/probe $(if $(filter agent-batch-public,$@),batch-public,batch) "$$tmp"

agent-batch-check: $(SB)/probe corpus-checks $(EXPORT)
	@set -eu; tmp=$$(mktemp -d $(SB)/checkbatch.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(SB)/probe batch "$$tmp" > "$$tmp/live"; cmp "$$tmp/live" agent/batch.json

.PHONY: agent-cost
agent-cost:
	@jq -ce --slurpfile runs agent/transfers.json -f agent/batch.jq agent/batch.json

.PHONY: agent-phases agent-phase-report
$(SB)/phase-695 $(SB)/phase-agent: $(SG_BASE) agent/phase.sh bench/arena/trace.blood bench/arena/phases.blood bench/arena/layout.blood bench/round/Golden.ndjson.gz
	@sh agent/phase.sh $(@F) >&2

$(SB)/split: $(SG_BASE) $(wildcard bench/arena/*.blood) agent/phase.blood agent/phase_main.blood
	@set -eu; mkdir -p $(SB); tmp=$$(mktemp -d $(SB)/split.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	cp bench/arena/*.blood agent/phase.blood agent/phase_main.blood "$$tmp/src/"; \
	kit=$$PWD/$(BLOOD); (cd "$$tmp" && "$$kit" build blood_lean.phase.main --release --opt 1 --offline -o bin >&2); mv "$$tmp/bin" $@

agent-phases: $(SB)/phase-695 $(SB)/phase-agent $(SB)/split
	@set -eu; tmp=$$(mktemp -d $(SB)/phases.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	sh bench/arena/replay-input.sh mathlib "$$tmp"; $(SB)/split run "$$tmp/good/mathlib.ndjson"

agent-phase-report: $(SB)/split
	@$(SB)/split read "$${FILE:-agent/phase.json}"
