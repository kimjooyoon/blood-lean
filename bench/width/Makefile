include bench/arena/Makefile

WIDTH := .build/arena-width
WIDTH_DIR := bench/width
.PHONY: width replay-width width-table width-node verify-width

$(WIDTH)/sha256: $(SOURCES) $(BLOOD) $(KERNEL) $(GOLD) $(WIDTH_DIR)/policy.patch $(WIDTH_DIR)/Makefile
	@set -eu; test "$$(uname -sm)" = "Darwin arm64"; root=$$PWD; mkdir -p $(WIDTH); \
	tmp=$$(mktemp -d $(WIDTH)/build.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	(cd .build/golden && shasum -a 256 -c -s sha256); \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	patch -s -f -F0 -d "$$tmp" -p1 < $(WIDTH_DIR)/policy.patch; \
	(cd "$$tmp" && mkdir raw && \
	    "$$root/$(BLOOD)" build blood_lean.arena.main $(FLAGS) --pgo generate="$$PWD/raw" -o train && \
	    LLVM_PROFILE_FILE="$$PWD/raw/kernel.profraw" ./train "$$root/.build/golden/kernel.ndjson" && \
	    xcrun llvm-profdata merge -o kernel.profdata raw/kernel.profraw && \
	    "$$root/$(BLOOD)" build blood_lean.arena.main $(FLAGS) --pgo use="$$PWD/kernel.profdata" -o kernel) >&2; \
	for n in 2 4 8; do "$$tmp/kernel" .build/golden/kernel.ndjson --workers "$$n"; done; \
	"$$tmp/kernel" .build/golden/kernel.ndjson; \
	if "$$tmp/kernel" .build/golden/kernel.ndjson --workers 0; then exit 1; else test $$? = 2; fi; \
	(cd .build/golden && shasum -a 256 -c -s sha256); \
	mv "$$tmp/kernel" $(WIDTH)/kernel; \
	shasum -a 256 $(WIDTH)/kernel .build/golden/kernel.ndjson $(WIDTH_DIR)/policy.patch > "$$tmp/sha256"; \
	mv "$$tmp/sha256" "$@"

width: $(WIDTH)/sha256
	@shasum -a 256 -c -s $(WIDTH)/sha256
	@printf '%s\n' '$(WIDTH)/kernel' >&2

replay-width: width replay-inputs local-inputs $(STANDINGS)
	@sh bench/arena/replay.sh "$(STANDINGS)" "$@"

width-node: $(STANDINGS)
	@$(STANDINGS) --width-node "$(or $(KEY),root)"

width-table: $(STANDINGS)
	@$(STANDINGS) --width-table "$${FILE:-$(WIDTH_DIR)/replay.json}"

verify-width: $(STANDINGS)
	@$(STANDINGS) --width-table "$(WIDTH_DIR)/replay.json" | cmp - $(WIDTH_DIR)/arena.tsv
