include bench/stride/Makefile
include bench/flow/build.mk

.PHONY: flow flow-check flow-capture flow-table flow-node verify-flow
$(FLOW)/measure: $(SOURCES) $(BLOOD) $(KERNEL) $(FLOW_CODE) $(FLOW_DIR)/measure.blood $(FLOW_DIR)/replay.blood $(FLOW_DIR)/Makefile
	@set -eu; root=$$PWD; mkdir -p $(FLOW); tmp=$$(mktemp -d $(FLOW)/report.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	cp $(FLOW_DIR)/kernel.blood "$$tmp/src/stream.blood"; \
	cp $(FLOW_DIR)/replay.blood $(FLOW_DIR)/measure.blood "$$tmp/src/"; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build blood_lean.streams.main --release --opt 1 --offline -o measure) >&2; \
	mv "$$tmp/measure" "$@"

flow: $(FLOW)/arena

flow-check: flow $(LAB) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(FLOW)/check.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	sh $(FLOW_DIR)/controls.sh "$$tmp"

flow-capture: flow $(FLOW)/measure $(LAB) .build/arena-2027-01-01/sha256
	@set -eu; tmp=$$(mktemp -d $(FLOW)/check.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(FLOW)/measure run "$$tmp"

flow-table: $(FLOW)/measure
	@$(FLOW)/measure table "$${FILE:-$(FLOW_DIR)/results.json}"

flow-node: $(FLOW)/measure
	@$(FLOW)/measure node "$${KEY:-root}"

verify-flow: $(FLOW)/measure
	@set -eu; tmp=$$(mktemp -d $(FLOW)/verify.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(FLOW)/measure table $(FLOW_DIR)/results.json > "$$tmp/table"; cmp "$$tmp/table" $(FLOW_DIR)/arena.tsv
