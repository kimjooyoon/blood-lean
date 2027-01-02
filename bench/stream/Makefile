include agent/Makefile
.DEFAULT_GOAL := stream

ST := bench/stream
SO := .build/stream
ST_DEPS := $(SG_BASE) $(ST)/input.sha256 $(ST)/applied.sha256 $(ST)/input.patch $(ST)/gather.patch $(ST)/read.blood

.PHONY: stream stream-tools stream-check stream-report stream-phases stream-run verify-stream
stream: $(SO)/blood-lean $(SO)/arena

$(SO)/blood-lean: $(ST_DEPS) $(AG_DEPS)
	@sh agent/build.sh blood-lean stream >&2

$(SO)/arena: $(ST_DEPS) $(ROUND_DEPS) bench/scratch/build.sh
	@sh bench/scratch/build.sh arena stream >&2

$(SO)/binders: $(ST_DEPS) $(wildcard bench/binders/*.blood) bench/scratch/build.sh
	@sh bench/scratch/build.sh binders stream >&2

$(SO)/phase-stream: $(ST_DEPS) agent/phase.sh bench/arena/trace.blood bench/arena/phases.blood bench/arena/layout.blood bench/round/Golden.ndjson.gz
	@sh agent/phase.sh phase-stream >&2

$(SO)/compare: $(ST_DEPS) $(wildcard bench/arena/*.blood) $(ST)/stream_main.blood $(ST)/compare.blood agent/phase.blood
	@set -eu; mkdir -p $(SO); tmp=$$(mktemp -d $(SO)/compare.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	cp bench/arena/*.blood agent/phase.blood $(ST)/stream_main.blood $(ST)/compare.blood "$$tmp/src/"; \
	kit=$$PWD/$(BLOOD); (cd "$$tmp" && "$$kit" build blood_lean.stream.main --release --opt 1 --offline -o bin >&2); mv "$$tmp/bin" $@

stream-tools: $(SO)/blood-lean $(BIN)
	@sh agent/test.sh stream

stream-phases: $(SO)/phase-stream $(SB)/phase-agent $(SB)/split
stream-run: $(SO)/arena $(SB)/arena $(SO)/compare
stream-run stream-phases:
	@set -eu; file="$${FILE:-}"; if test -z "$$file"; then \
	tmp=$$(mktemp -d $(SO)/input.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	sh bench/arena/replay-input.sh mathlib "$$tmp" >&2; file="$$tmp/good/mathlib.ndjson"; fi; \
	$(if $(filter stream-phases,$@),$(SB)/split run-stream,$(SO)/compare run) "$$file"

.PHONY: stream-test stream-proofs stream-large
$(SO)/test: $(ST_DEPS) $(ST)/audit.blood $(ST)/test.blood $(ST)/test_main.blood
	@set -eu; mkdir -p $(SO); tmp=$$(mktemp -d $(SO)/test.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	profile=stream; . bench/scratch/profile.sh; apply_kernel "$$tmp"; \
	cp $(ST)/audit.blood "$$tmp/vendor/leaner/src/stream_audit.blood"; \
	cp $(ST)/test.blood $(ST)/test_main.blood "$$tmp/src/"; \
	kit=$$PWD/$(BLOOD); (cd "$$tmp" && "$$kit" build blood_lean.stream_test.main --release --opt 1 --offline -o bin >&2); mv "$$tmp/bin" $@

stream-proofs:
	@lean -DwarningAsError=true $(ST)/Gather.lean

stream-test: $(SO)/test .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(SO)/test-data.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	good=.build/arena-2027-01-01/good/other; first=$$good/format-version-escaped.ndjson; \
	second=$$good/names-same-spelling.ndjson; \
	head -c 101 "$$first" >"$$tmp/cut"; \
	{ head -n 2 "$$second"; printf '%s\n' '{'; cat "$$second"; } > "$$tmp/invalid"; \
	$(SO)/test "$$first" "$$second" "$$tmp/cut" "$$tmp/invalid"

stream-check: stream-proofs stream-test stream-tools $(SO)/arena $(SO)/binders $(LAB) .build/arena-2027-01-01/sha256
	@$(MAKE) -s -f bench/binders/Makefile .build/binders/oracle >&2
	@sh bench/scratch/check.sh stream

stream-large: $(SO)/arena replay-inputs
	@sh bench/scratch/extra.sh stream

.PHONY: stream-kernel stream-pool stream-coverage
$(SO)/lab-trial: $(ST_DEPS) $(SG)/lab.sh $(RD)/Golden.ndjson.gz
	@sh $(SG)/lab.sh trial stream >&2

$(SO)/measure: $(SG_BUILD) $(ST)/trial_profile.blood $(ST)/controls.patch $(ST)/controls.sha256 $(SG)/entry.blood $(SG)/measure.blood $(SG)/recheck.blood $(wildcard bench/arena/*.blood) $(RD)/compare.blood $(RD)/delta_ci.blood
	@sh $(SG)/build.sh measure stream >&2

stream-kernel: .build/scratch/lab-695 $(SB)/lab-trial $(SO)/lab-trial $(SO)/measure $(REF)
	@$(SO)/measure kernel

stream-pool: $(SO)/measure
	@$(SO)/measure kernel pool $(ST)/kernel.json "$${FILE:-$(ST)/repeat.json}" "$${KEY:-total}"

stream-coverage: $(SO)/lab-trial $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(SO)/coverage.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(SO)/lab-trial smoke > "$$tmp/smoke"; jq -e '.smoke=="ok"' "$$tmp/smoke" >/dev/null; \
	$(SO)/lab-trial memo > "$$tmp/memo"; cmp "$$tmp/memo" agent/memo.json; \
	$(SO)/lab-trial schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(SO)/lab-trial semantics all > "$$tmp/semantics"; cmp "$$tmp/semantics" bench/semantics.json

stream-report: $(SO)/measure $(SO)/compare $(SB)/split
	@set -eu; tmp=$$(mktemp -d $(SO)/report.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(SO)/measure kernel pool $(ST)/kernel.json $(ST)/repeat.json total > "$$tmp/wtn"; \
	$(SB)/split read-stream $(ST)/phase.json > "$$tmp/phase"; \
	$(SO)/compare read $(ST)/release.json > "$$tmp/release"; \
	jq -sce --arg key "$${KEY:-all}" -f $(ST)/report.jq "$$tmp/wtn" "$$tmp/phase" "$$tmp/release" \
	$(ST)/kernel.json $(ST)/repeat.json $(ST)/phase.json $(ST)/release.json $(ST)/checks.json

verify-stream: stream-proofs stream-test $(SO)/measure $(SO)/compare $(SB)/split
	@sh $(ST)/verify.sh

.PHONY: stream-node stream-entry
stream-node:
	@case "$${KEY:-root}" in root) jq -ce '.nodes.root' $(ST)/graph.json ;; \
	graph/*) jq -ce --arg key "$${KEY#graph/}" '.nodes[$$key]' $(ST)/graph.json ;; \
	wtn|mathlib|phases|check|all) $(MAKE) -s -f $(ST)/Makefile stream-report KEY="$$KEY" ;; \
	*) exit 2 ;; esac

stream-entry:
	@sh bench/arena/entry.sh stream
