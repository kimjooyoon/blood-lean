include bench/arena/Makefile

PACK := .build/packed
PK := bench/packed
.PHONY: packed lane-proof lane-audit replay-packed packed-table verify-packed

$(PACK)/blood-lean-10: $(PK)/ten.patch
$(PACK)/native $(PACK)/variant: $(wildcard $(PK)/*.blood)
$(PACK)/arena $(PACK)/blood-lean $(PACK)/blood-lean-10 $(PACK)/audit $(PACK)/native $(PACK)/variant: $(SOURCES) $(BLOOD) $(KERNEL) $(PK)/lanes.patch $(PK)/Makefile
	@set -eu; root=$$PWD; mkdir -p $(PACK); tmp=$$(mktemp -d $(PACK)/build.XXXXXXXX); \
	trap 'rm -rf "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	if test "$(@F)" != native; then patch -s -f -F0 -d "$$tmp/vendor/leaner" -p1 < $(PK)/lanes.patch; fi; \
	case "$(@F)" in \
	  arena) entry=blood_lean.arena.main ;; \
	  audit) entry=blood_lean.lab.main ;; \
	  native|variant) entry=blood_lean.packed.main; cp $(PK)/*.blood "$$tmp/src/" ;; \
	  blood-lean-10) entry=blood_lean.main; patch -s -f -F0 -d "$$tmp" -p1 < $(PK)/ten.patch ;; \
	  *) entry=blood_lean.main ;; \
	esac; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build "$$entry" $(FLAGS) -o kernel) >&2; \
	mv "$$tmp/kernel" "$@"

lane-proof:
	@lean -DwarningAsError=true $(PK)/Lanes.lean

lane-audit: lane-proof $(PACK)/audit
	@$(PACK)/audit memo | cmp - $(PK)/audit.json

packed: lane-audit $(PACK)/blood-lean $(PACK)/arena

.PHONY: packed-10 study wtn-table verify-study
packed-10: lane-audit $(PACK)/blood-lean-10

replay-packed: packed replay-inputs local-inputs $(STANDINGS)
	@sh bench/arena/replay.sh "$(STANDINGS)" "$@"

packed-table: $(STANDINGS)
	@$(STANDINGS) --packed-table "$${FILE:-$(PK)/replay.json}"

verify-packed: lane-audit $(STANDINGS)
	@$(STANDINGS) --packed-table "$(PK)/replay.json" | cmp - $(PK)/arena.tsv

study: packed packed-10 $(PACK)/native $(PACK)/variant $(BIN) $(REF) $(EXPORT)
	@set -eu; if ! test -s .build/wtn/Chain.ndjson || ! test -s .build/wtn/Budget.ndjson; then $(MAKE) -s wtn >&2; fi; \
	tmp=$$(mktemp -d $(PACK)/visit.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	$(PACK)/native run "$$tmp"

wtn-table: $(PACK)/native
	@$(PACK)/native table "$${FILE:-$(PK)/wtn.json}"

verify-study: $(PACK)/native
	@$(PACK)/native table "$(PK)/wtn.json" | cmp - $(PK)/wtn.tsv
