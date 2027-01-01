include bench/dispatch/Makefile

ST := .build/stride
SD := bench/stride
STRIDE_INPUTS := $(SOURCES) $(BLOOD) $(KERNEL) $(SD)/Makefile $(PK)/lanes.patch $(DG)/cycle.patch $(SD)/work.patch
.PHONY: stride stride-proof stride-check stride-local stride-study stride-node stride-table stride-gate stride-extra verify-stride

$(ST)/variant: $(wildcard $(PK)/*.blood) $(SD)/train.patch
$(ST)/blood-lean $(ST)/arena $(ST)/variant $(ST)/lab: $(STRIDE_INPUTS) $(GOLD) $(PK)/ten.patch
	@set -eu; test "$$(uname -sm)" = "Darwin arm64"; root=$$PWD; mkdir -p $(ST); \
	tmp=$$(mktemp -d $(ST)/build.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	gold=.build/golden/kernel.ndjson; \
	printf '%s  %s\n' 48b9fcdb0c65d48635ddd71cfc71c9b1caacdea1eb184254a9589b2b8a3e7a11 "$$gold" | shasum -a 256 -c -s; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	for p in $(PK)/lanes.patch $(DG)/cycle.patch $(SD)/work.patch; do patch -s -f -F0 -d "$$tmp/vendor/leaner" -p1 < "$$p"; done; \
	if test "$(@F)" != lab; then patch -s -f -F0 -d "$$tmp" -p1 < $(PK)/ten.patch; fi; \
	case "$(@F)" in \
	  blood-lean) entry=blood_lean.main; set -- replay "$$gold" Golden.beta ;; \
	  arena) entry=blood_lean.arena.main; set -- "$$gold" ;; \
	  lab) entry=blood_lean.lab.main; set -- arena-env "$$gold" ;; \
	  variant) entry=blood_lean.packed.main; cp $(PK)/*.blood "$$tmp/src/"; \
	    patch -s -f -F0 -d "$$tmp" -p1 < $(SD)/train.patch; set -- golden ;; \
	esac; \
	(cd "$$tmp" && mkdir raw && "$$root/$(BLOOD)" build "$$entry" $(FLAGS) --pgo generate="$$PWD/raw" -o train) >&2; \
	LLVM_PROFILE_FILE="$$root/$$tmp/raw/kernel.profraw" "$$tmp/train" "$$@" > "$$tmp/check"; \
	case "$(@F)" in \
	  lab) jq -e '.decision=="accept" and .checked==2330 and .deep==false' "$$tmp/check" >/dev/null ;; \
	  blood-lean) jq -e '.status=="verified" and .checked==2330' "$$tmp/check" >/dev/null ;; \
	  variant) grep -qx verified "$$tmp/check" ;; \
	esac; \
	xcrun llvm-profdata merge -o "$$tmp/kernel.profdata" "$$tmp/raw/kernel.profraw"; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build "$$entry" $(FLAGS) --pgo use="$$PWD/kernel.profdata" -o kernel) >"$$tmp/log" 2>&1 || { cat "$$tmp/log" >&2; exit 1; }; \
	cat "$$tmp/log" >&2; \
	awk '/pgo: [1-9][0-9]* stale fn|top stale:|profile data may be out of date/ {bad=1} END {exit bad}' "$$tmp/log"; \
	"$$tmp/kernel" "$$@" > "$$tmp/result"; cmp "$$tmp/result" "$$tmp/check"; \
	(cd .build/golden && shasum -a 256 -c -s sha256); \
	mv "$$tmp/kernel" "$@"

$(ST)/measure: $(STRIDE_INPUTS) $(PK)/study.blood $(wildcard $(DG)/*.blood) $(SD)/pair.patch $(SD)/gate.blood $(SD)/Stride.lean
	@set -eu; root=$$PWD; mkdir -p $(ST); tmp=$$(mktemp -d $(ST)/measure.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	cp $(DG)/*.blood $(PK)/study.blood $(SD)/gate.blood "$$tmp/src/"; \
	patch -s -f -F0 -d "$$tmp" -p1 < $(SD)/pair.patch; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build blood_lean.dispatch.main $(FLAGS) -o measure) >&2; \
	mv "$$tmp/measure" "$@"

stride: lane-audit $(ST)/blood-lean $(ST)/arena

stride-local: $(ST)/arena $(ST)/lab .build/arena-2027-01-01/sha256
	@set -eu; root=$$PWD; tmp=$$(mktemp -d $(ST)/local.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	mkdir "$$tmp/.build"; \
	for f in src scripts tests bench Makefile *.lean lean-toolchain package.blood package.lock workspace.blood lakefile.toml lake-manifest.json; do ln -s "$$root/$$f" "$$tmp/$$f"; done; \
	ln -s "$$root/.build/arena-2027-01-01" "$$tmp/.build/arena-2027-01-01"; \
	ln -s "$$root/$(ST)/arena" "$$tmp/.build/blood-lean-arena"; \
	(cd "$$tmp" && "$$root/$(ST)/lab" arena-local) > "$$tmp/verified"; cmp "$$tmp/verified" bench/arena.json

stride-proof:
	@lean -DwarningAsError=true $(SD)/Stride.lean

stride-check: stride stride-proof stride-local $(REF) $(BIN) corpus-checks
	@set -eu; tmp=$$(mktemp -d $(ST)/verify.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	$(ST)/lab smoke >&2; \
	$(ST)/lab memo > "$$tmp/memo"; cmp "$$tmp/memo" $(PK)/audit.json; \
	$(ST)/lab schedule all > "$$tmp/schedule"; cmp "$$tmp/schedule" bench/scheduling.json; \
	$(ST)/lab semantics all > "$$tmp/transfers"; cmp "$$tmp/transfers" bench/semantics.json

stride-study: stride-check dispatch $(DU)/variant $(ST)/variant $(ST)/measure
	@set -eu; tmp=$$(mktemp -d $(ST)/visit.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	$(ST)/measure run "$$tmp"

stride-extra: $(ST)/measure $(ST)/arena stride-local
	@set -eu; tmp=$$(mktemp -d $(ST)/extra.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	$(ST)/measure extra "$$tmp"

stride-node: $(ST)/measure
	@$(ST)/measure node "$${KEY:-root}"

stride-table: $(ST)/measure
	@$(ST)/measure table "$${FILE:-$(SD)/wtn.json}"

stride-gate: $(ST)/measure
	@$(ST)/measure gate all

verify-stride: $(ST)/measure
	@set -eu; tmp=$$(mktemp -d $(ST)/report.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	for key in wtn repeat; do $(ST)/measure table "$(SD)/$$key.json" > "$$tmp/$$key"; cmp "$$tmp/$$key" "$(SD)/$$key.tsv"; done; \
	$(ST)/measure gate all > "$$tmp/gate"; cmp "$$tmp/gate" "$(SD)/gate.json"
