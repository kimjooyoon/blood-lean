FLOW_DIR := bench/flow
FLOW := .build/flow
FLOW_CODE := $(FLOW_DIR)/kernel.blood $(FLOW_DIR)/entry.blood $(FLOW_DIR)/resident.patch $(FLOW_DIR)/build.mk
FLOW_GOLD := .build/golden/kernel.ndjson
FLOW_DIGEST := 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11

$(FLOW)/arena: $(SOURCES) $(BLOOD) $(KERNEL) $(GOLD) $(FLOW_CODE)
	@set -eu; test "$$(uname -sm)" = "Darwin arm64"; mkdir -p $(FLOW); root=$$PWD; \
	tmp=$$(mktemp -d $(FLOW)/build.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	printf '%s  %s\n' "$(FLOW_DIGEST)" "$(FLOW_GOLD)" | shasum -a 256 -c -s; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	patch -s -f -F0 -d "$$tmp/vendor/leaner" -p1 < $(FLOW_DIR)/resident.patch; \
	cp $(FLOW_DIR)/kernel.blood "$$tmp/src/stream.blood"; cp $(FLOW_DIR)/entry.blood "$$tmp/src/flow.blood"; \
	(cd "$$tmp" && mkdir raw && "$$root/$(BLOOD)" build blood_lean.flow.main $(FLAGS) --pgo generate="$$PWD/raw" -o train) >&2; \
	LLVM_PROFILE_FILE="$$root/$$tmp/raw/train.profraw" "$$tmp/train" --stream 6681566 1 < $(FLOW_GOLD) > "$$tmp/trial"; \
	jq -e '.workers==1 and .checked==2330 and .theorems==979 and .deep==false' "$$tmp/trial" >/dev/null; \
	xcrun llvm-profdata merge -o "$$tmp/profile" "$$tmp/raw/train.profraw"; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build blood_lean.flow.main $(FLAGS) --pgo use="$$PWD/profile" -o arena) > "$$tmp/log" 2>&1 || { cat "$$tmp/log" >&2; exit 1; }; \
	cat "$$tmp/log" >&2; awk '/pgo: [1-9][0-9]* stale fn|top stale:|profile data may be out of date/ {bad=1} END {exit bad}' "$$tmp/log"; \
	"$$tmp/arena" "$(FLOW_GOLD)"; \
	"$$tmp/arena" --stream 6681566 1 < $(FLOW_GOLD) > "$$tmp/result"; \
	jq -s -e 'map(del(.load_ns,.verify_ns))|.[0]==.[1]' "$$tmp/trial" "$$tmp/result" >/dev/null; \
	printf '%s  %s\n' "$(FLOW_DIGEST)" "$(FLOW_GOLD)" | shasum -a 256 -c -s; \
	mv "$$tmp/arena" "$@"
