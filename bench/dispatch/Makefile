include bench/packed/Makefile

DU := .build/dispatch
DG := bench/dispatch
.PHONY: dispatch dispatch-check dispatch-study dispatch-table dispatch-node verify-dispatch
$(DU)/blood-lean: $(PK)/ten.patch
$(DU)/variant: $(wildcard $(PK)/*.blood)
$(DU)/measure: $(PK)/study.blood $(wildcard $(DG)/*.blood)
$(DU)/blood-lean $(DU)/variant $(DU)/lab $(DU)/measure: $(SOURCES) $(BLOOD) $(KERNEL) $(DG)/Makefile $(PK)/lanes.patch $(DG)/cycle.patch
	@set -eu; root=$$PWD; mkdir -p $(DU); tmp=$$(mktemp -d $(DU)/build.XXXXXXXX); \
	trap 'rm -rf "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	if test "$(@F)" != measure; then \
	    patch -s -f -F0 -d "$$tmp/vendor/leaner" -p1 < $(PK)/lanes.patch; \
	    patch -s -f -F0 -d "$$tmp/vendor/leaner" -p1 < $(DG)/cycle.patch; \
	fi; \
	case "$(@F)" in \
	  blood-lean) entry=blood_lean.main; patch -s -f -F0 -d "$$tmp" -p1 < $(PK)/ten.patch ;; \
	  lab) entry=blood_lean.lab.main ;; \
	  variant) entry=blood_lean.packed.main; cp $(PK)/*.blood "$$tmp/src/" ;; \
	  measure) entry=blood_lean.dispatch.main; cp $(DG)/*.blood $(PK)/study.blood "$$tmp/src/" ;; \
	esac; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build "$$entry" $(FLAGS) -o kernel) >&2; \
	mv "$$tmp/kernel" "$@"

dispatch: lane-audit $(DU)/blood-lean

dispatch-check: dispatch $(DU)/lab $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(DU)/verify.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	$(DU)/lab smoke >&2; \
	$(DU)/lab schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(DU)/lab semantics all > "$$tmp/transfers"; cmp "$$tmp/transfers" bench/semantics.json

dispatch-study: dispatch-check packed-10 $(PACK)/variant $(DU)/variant $(DU)/measure
	@set -eu; tmp=$$(mktemp -d $(DU)/visit.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	$(DU)/measure run "$$tmp"

dispatch-table: $(DU)/measure
	@$(DU)/measure table "$${FILE:-$(DG)/wtn.json}"

export KEY
dispatch-node: $(DU)/measure
	@$(DU)/measure node "$${KEY:-root}"

verify-dispatch: $(DU)/measure
	@$(DU)/measure table "$(DG)/wtn.json" | cmp - $(DG)/wtn.tsv
