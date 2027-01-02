include bench/bounded/Makefile
.DEFAULT_GOAL := verify-inversion
INV := bench/inversion
INV_BIN := .build/inversion

$(INV_BIN)/source: $(BLOOD) $(KERNEL) $(INV)/source.blood $(INV)/Makefile
	@set -eu; root=$$PWD; mkdir -p $(INV_BIN); tmp=$$(mktemp -d $(INV_BIN)/build.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R vendor package.blood package.lock workspace.blood "$$tmp/"; mkdir "$$tmp/src"; cp $(INV)/source.blood "$$tmp/src/"; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build blood_lean.inversion.main --release --opt 1 --offline -o source) >&2; \
	mv "$$tmp/source" "$@"

$(INV_BIN)/masks: $(BD_BASE) $(INV)/audit.sh $(INV)/masks.blood $(FS)/counts.blood $(RL)/weigh_main.blood
	@bash $(INV)/audit.sh

.PHONY: inversion-proof inversion-check inversion-report verify-inversion
inversion-proof:
	@lean -DwarningAsError=true $(INV)/Lanes.lean

inversion-check: $(INV_BIN)/source $(INV_BIN)/masks $(BD_BIN)/arena $(BD_BIN)/smoke $(EXPORT) $(REF)
	@set -eu; tmp=$$(mktemp $(INV_BIN)/case.XXXXXXXX); trap 'rm -f "$$tmp"' EXIT; \
	bash $(INV)/check.sh > "$$tmp"; cmp "$$tmp" $(INV)/report.json

inversion-report:
	@cd $(INV) && shasum -a 256 -c -s sha256 && cat report.json

verify-inversion: inversion-proof inversion-check
	@$(MAKE) -s -f $(INV)/Makefile inversion-report
