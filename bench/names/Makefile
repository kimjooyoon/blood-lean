include bench/stride/Makefile
include bench/names/build.mk

.PHONY: names names-binaries
names: $(NAMES)/blood-lean

names-binaries: names $(NAMES)/control $(NAMES)/variant

.PHONY: names-audit names-local
$(NAMES)/audit: $(NAME_INPUTS) $(ND)/Makefile $(ND)/audit_entry.blood $(ND)/audit.blood
	@set -eu; root=$$PWD; mkdir -p $(NAMES); tmp=$$(mktemp -d $(NAMES)/audit.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	for p in $(PK)/lanes.patch $(DG)/cycle.patch $(SD)/work.patch; do patch -s -f -F0 -d "$$tmp/vendor/leaner" -p1 < "$$p"; done; \
	for p in $(PK)/ten.patch $(ND)/index.patch; do patch -s -f -F0 -d "$$tmp" -p1 < "$$p"; done; \
	cp $(ND)/audit_entry.blood $(ND)/audit.blood "$$tmp/src/"; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build blood_lean.names.main --release --opt 1 --offline -o audit) >&2; \
	mv "$$tmp/audit" "$@"

names-audit: $(NAMES)/audit
	@$(NAMES)/audit public

names-local: $(NAMES)/audit
	@$(NAMES)/audit wtn

.PHONY: names-node names-proof names-check names-study names-table names-gate verify-names
$(NAMES)/measure: $(NAME_INPUTS) $(NAME_TIMING) $(ND)/Makefile $(ND)/gate.blood $(ND)/measure.patch $(SD)/pair.patch $(wildcard $(DG)/*.blood)
	@set -eu; root=$$PWD; mkdir -p $(NAMES); tmp=$$(mktemp -d $(NAMES)/report.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	cp $(DG)/*.blood $(PK)/study.blood $(ND)/gate.blood "$$tmp/src/"; \
	for p in $(SD)/pair.patch $(ND)/time.patch $(ND)/measure.patch; do patch -s -f -F0 -d "$$tmp" -p1 < "$$p"; done; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build blood_lean.dispatch.main --release --opt 1 --offline -o measure) >&2; \
	mv "$$tmp/measure" "$@"

names-node: $(NAMES)/measure
	@$(NAMES)/measure node "$${KEY:-root}"

names-proof: stride-proof
	@lean -DwarningAsError=true $(ND)/NameIndex.lean

names-check: names-proof $(NAMES)/audit names
	@set -eu; tmp=$$(mktemp -d $(NAMES)/check.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	for mode in public wtn; do \
	    test "$$mode" = public && key=public || key=local; \
	    $(NAMES)/audit "$$mode" > "$$tmp/$$key"; cmp "$$tmp/$$key" "$(ND)/$$key.json"; \
	done; \
	$(NAMES)/blood-lean replay .build/golden/kernel.ndjson Golden.branch.node 'Golden.«branch.node»' 'Golden.«증명 이름»' 'Golden.«123»' 'Golden.«a.b».«c d»' > "$$tmp/valid"; \
	jq -e '.status=="verified" and .checked==2330 and (.roots|length)==5' "$$tmp/valid" >/dev/null; \
	rc=0; $(NAMES)/blood-lean replay .build/golden/kernel.ndjson Golden.123 > "$$tmp/missing" || rc=$$?; \
	test "$$rc" = 1; jq -e '.status=="rejected" and .code=="missing_theorem"' "$$tmp/missing" >/dev/null

names-study: names-check names-binaries $(NAMES)/measure $(ST)/blood-lean $(BIN) $(REF) $(EXPORT)
	@set -eu; tmp=$$(mktemp -d $(NAMES)/study.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(NAMES)/measure run "$$tmp"

names-table: $(NAMES)/measure
	@$(NAMES)/measure table "$${FILE:-$(ND)/wtn.json}"

names-gate: $(NAMES)/measure
	@$(NAMES)/measure gate all

verify-names: $(NAMES)/measure
	@set -eu; tmp=$$(mktemp -d $(NAMES)/verify.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	for key in wtn repeat; do $(NAMES)/measure table "$(ND)/$$key.json" > "$$tmp/$$key"; cmp "$$tmp/$$key" "$(ND)/$$key.tsv"; done; \
	$(NAMES)/measure gate all > "$$tmp/gate"; cmp "$$tmp/gate" $(ND)/gate.json; \
	$(NAMES)/measure faults all
