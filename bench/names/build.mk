ND := bench/names
NAMES := .build/names
NAME_INPUTS := $(STRIDE_INPUTS) $(GOLD) $(PK)/ten.patch $(ND)/build.mk $(ND)/index.patch
NAME_TIMING := $(wildcard $(PK)/*.blood) $(SD)/train.patch $(ND)/time.patch

$(NAMES)/control $(NAMES)/variant: $(NAME_TIMING)
$(NAMES)/blood-lean $(NAMES)/control $(NAMES)/variant: $(NAME_INPUTS)
	@set -eu; test "$$(uname -sm)" = "Darwin arm64"; root=$$PWD; mkdir -p $(NAMES); \
	tmp=$$(mktemp -d $(NAMES)/build.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	gold=.build/golden/kernel.ndjson; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$gold" | shasum -a 256 -c -s; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	for p in $(PK)/lanes.patch $(DG)/cycle.patch $(SD)/work.patch; do patch -s -f -F0 -d "$$tmp/vendor/leaner" -p1 < "$$p"; done; \
	patch -s -f -F0 -d "$$tmp" -p1 < $(PK)/ten.patch; \
	if test "$(@F)" != control; then patch -s -f -F0 -d "$$tmp" -p1 < $(ND)/index.patch; fi; \
	case "$(@F)" in \
	  blood-lean) entry=blood_lean.main; set -- replay "$$gold" Golden.beta ;; \
	  control|variant) entry=blood_lean.packed.main; cp $(PK)/*.blood "$$tmp/src/"; \
	    patch -s -f -F0 -d "$$tmp" -p1 < $(SD)/train.patch; \
	    patch -s -f -F0 -d "$$tmp" -p1 < $(ND)/time.patch; set -- golden ;; \
	esac; \
	(cd "$$tmp" && mkdir raw && "$$root/$(BLOOD)" build "$$entry" $(FLAGS) --pgo generate="$$PWD/raw" -o train) >&2; \
	LLVM_PROFILE_FILE="$$root/$$tmp/raw/kernel.profraw" "$$tmp/train" "$$@" > "$$tmp/check"; \
	case "$(@F)" in \
	  blood-lean) jq -e '.status=="verified" and .checked==2330' "$$tmp/check" >/dev/null ;; \
	  control|variant) grep -qx verified "$$tmp/check" ;; \
	esac; \
	xcrun llvm-profdata merge -o "$$tmp/kernel.profdata" "$$tmp/raw/kernel.profraw"; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build "$$entry" $(FLAGS) --pgo use="$$PWD/kernel.profdata" -o kernel) >"$$tmp/log" 2>&1 || { cat "$$tmp/log" >&2; exit 1; }; \
	cat "$$tmp/log" >&2; \
	awk '/pgo: [1-9][0-9]* stale fn|top stale:|profile data may be out of date/ {bad=1} END {exit bad}' "$$tmp/log"; \
	"$$tmp/kernel" "$$@" > "$$tmp/result"; cmp "$$tmp/result" "$$tmp/check"; \
	(cd .build/golden && shasum -a 256 -c -s sha256); \
	mv "$$tmp/kernel" "$@"
