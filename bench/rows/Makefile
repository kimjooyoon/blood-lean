TRIAL := rows
TRIAL_DEPS := bench/rows/stack.sha256 bench/packed/lanes.patch bench/dispatch/cycle.patch bench/stride/work.patch bench/rows/slots.patch
include bench/scratch/Makefile

.PHONY: rows-agent rows-keys
$(SB)/audit: $(SP)/collisions.blood
$(SB)/cli: $(SG_BUILD)
	@sh $(SG)/build.sh cli rows >&2

rows-proof: rows-keys
rows-keys:
	@for proof in bench/packed/Lanes.lean bench/stride/Stride.lean $(SP)/Keys.lean; do lean -DwarningAsError=true "$$proof" || exit 1; done

rows-agent: $(SB)/cli $(BIN)
	@sh $(SP)/agent.sh

rows-check: rows-agent

.PHONY: rows-extras
rows-extras: $(SB)/arena $(RB)/arena-695 $(SB)/measure replay-inputs
	@set -eu; tmp=$$(mktemp -d $(SB)/extra.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(SB)/measure run extras "$$tmp"

.PHONY: rows-reproduce rows-entry
rows-reproduce: $(SG_BASE) $(RD)/Golden.ndjson.gz
	@sh $(SP)/reproduce.sh

rows-entry:
	@sh bench/arena/entry.sh rows

.PHONY: rows-coverage
rows-check: rows-coverage
rows-coverage: $(SB)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(SB)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(SB)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(SB)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" bench/packed/audit.json; \
	$(SB)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(SB)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json
