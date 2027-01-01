include bench/flow/Makefile

.PHONY: flow-audit flow-mutants verify-flow-mutants
$(FLOW)/audit: $(SOURCES) $(BLOOD) $(KERNEL) $(FLOW_CODE) $(FLOW_DIR)/audit.blood $(FLOW_DIR)/audit_entry.blood $(FLOW_DIR)/replay.blood $(FLOW_DIR)/audit.mk
	@set -eu; root=$$PWD; mkdir -p $(FLOW); tmp=$$(mktemp -d $(FLOW)/report.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	cp $(FLOW_DIR)/kernel.blood "$$tmp/src/stream.blood"; \
	cp $(FLOW_DIR)/replay.blood $(FLOW_DIR)/audit.blood $(FLOW_DIR)/audit_entry.blood "$$tmp/src/"; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build blood_lean.flowaudit.main --release --opt 1 --offline -o audit) >&2; \
	mv "$$tmp/audit" "$@"

flow-audit: verify-flow $(FLOW)/audit
	@$(FLOW)/audit audit

flow-mutants: flow $(FLOW)/audit $(EXPORT) $(REF)
	@set -eu; tmp=$$(mktemp -d $(FLOW)/mutants.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(FLOW)/audit mutants "$$tmp"

verify-flow-mutants: flow $(FLOW)/audit $(EXPORT) $(REF)
	@set -eu; tmp=$$(mktemp -d $(FLOW)/mutants.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(FLOW)/audit mutants "$$tmp" > "$$tmp/study"; cmp "$$tmp/study" $(FLOW_DIR)/controls.json
