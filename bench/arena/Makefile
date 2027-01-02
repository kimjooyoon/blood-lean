include Makefile

STANDINGS := .build/blood-lean-standings
export FILE CHECKER
.PHONY: standings table compare controls peers snapshot cases local-inputs checker verify
$(STANDINGS): $(SOURCES) $(BLOOD) $(KERNEL) bench/arena/Makefile $(wildcard bench/arena/*.blood)
	@set -eu; root=$$PWD; mkdir -p .build; temp=$$(mktemp -d .build/standings.XXXXXXXX); \
	trap 'rm -rf "$$temp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$temp/"; \
	cp bench/arena/*.blood "$$temp/src/"; \
	(cd "$$temp" && "$$root/$(BLOOD)" build blood_lean.standings.main --release --opt 1 --offline -o "$$root/$@") >&2

PEERS := .build/arena-peers
OUT := .build/arena-compare

$(PEERS)/sha256: bench/arena/compilers.lock bench/arena/peers.sh $(BLOOD)
	@sh bench/arena/peers.sh >&2

peers: $(PEERS)/sha256
	@cd $(PEERS) && shasum -a 256 -c sha256 >&2

local-inputs:
	@$(MAKE) -s $(ARENA_BIN) .build/arena-2027-01-01/sha256 >&2

compare snapshot: local-inputs peers
standings table compare snapshot: $(STANDINGS)
	@set -eu; temp=$$(mktemp -d .build/arena-board.XXXXXXXX); trap 'rm -rf "$$temp"' EXIT; \
	input=$${FILE:-}; if test -z "$$input"; then \
		input="$$temp/results.json"; \
		curl -fsSL --retry 2 --max-time 90 --max-filesize 67108864 'https://arena.lean-lang.org/results.json' -o "$$input"; \
	fi; \
	case "$@" in \
		standings) $(STANDINGS) "$$input" ;; \
		table) $(STANDINGS) --table "$$input" ;; \
		compare|snapshot) \
			$(STANDINGS) --compare "$$input" "$$temp"; \
			mkdir -p $(OUT); \
			if test -n "$${FILE:-}"; then cp "$$input" "$$temp/results.json"; fi; \
			mv "$$temp/results.json" "$(OUT)/results.json"; \
			for f in standings.json official.tsv mac.tsv mac.json cases.tsv; do mv "$$temp/$$f" "$(OUT)/$$f"; done; \
			if test "$@" = snapshot; then \
				cp $(OUT)/standings.json bench/; \
				cp $(OUT)/official.tsv $(OUT)/mac.tsv $(OUT)/mac.json $(OUT)/cases.tsv bench/arena/; \
			fi ;; \
	esac

.PHONY: summary
cases summary: $(STANDINGS)
	@data=bench/arena/mac.json; if test -f "$(OUT)/mac.json"; then data=$(OUT)/mac.json; fi; \
	$(STANDINGS) --$@ "$${FILE:-$$data}"

checker: $(STANDINGS)
	@$(STANDINGS) --checker "$${CHECKER:-blood-lean}"

verify: $(STANDINGS) controls
	@set -eu; if test -n "$${FILE:-}"; then \
	    tmp=$$(mktemp .build/replay.XXXXXXXX); trap 'rm -f "$$tmp"' EXIT; \
	    $(STANDINGS) "$$FILE" >"$$tmp"; cmp "$$tmp" bench/standings.json; \
	fi; $(STANDINGS) --verify
	@$(STANDINGS) --coverage bench/arena | cmp - bench/arena/coverage.json
	@$(STANDINGS) --local-table bench/arena | cmp - bench/arena/local.tsv
	@$(STANDINGS) --bottleneck bench/arena | cmp - bench/arena/bottleneck.tsv
	@$(STANDINGS) --memory-table bench/arena | cmp - bench/arena/memory.tsv
	@$(STANDINGS) --cost-table bench/arena | cmp - bench/arena/cost.tsv

controls: $(STANDINGS)
	@$(STANDINGS) --controls

.PHONY: delta corpus-delta
ARENA_BASE := ed8ac5cb1758f28db5a23ea22fdc65e2e4c8bffc
ARENA_HASH := f85ebdea6912a980f815c62a24023eabf36fab566ae6e0e8670fcf1cd33250c8
delta paired-archive verify-archive: ARENA_REPORT = mac.json
corpus-delta paired verify-paired: ARENA_REPORT = corpus.json
corpus-delta paired verify-paired: ARENA_HASH = 0ccedbbe5183370a45ab05a2f76524f84cbe2c3af9a472cda7fbc8c22608ad18
paired paired-archive: $(ARENA_BIN)
paired-archive: .build/arena-2027-01-01/sha256
.PHONY: paired paired-archive verify-paired verify-archive
export BEFORE
delta corpus-delta paired paired-archive verify-archive verify-paired: $(STANDINGS)
	@set -eu; tmp=$$(mktemp .build/arena-baseline.XXXXXXXX); trap 'rm -f "$$tmp"' EXIT; \
	if git cat-file -e "$(ARENA_BASE):bench/arena/$(ARENA_REPORT)" 2>/dev/null; then \
		git show "$(ARENA_BASE):bench/arena/$(ARENA_REPORT)" >"$$tmp"; \
	else \
		curl -fsSL --max-filesize 8388608 --max-time 30 \
			https://raw.githubusercontent.com/kimjooyoon/blood-lean/$(ARENA_BASE)/bench/arena/$(ARENA_REPORT) -o "$$tmp"; \
	fi; \
	printf '%s  %s\n' "$(ARENA_HASH)" "$$tmp" | shasum -a 256 -c -s; \
	case "$@" in \
		paired|paired-archive) sh bench/arena/paired.sh "$@" "$(ARENA_BASE)" "$$tmp" "$(STANDINGS)"; exit ;; \
		verify-paired) $(STANDINGS) --verify-paired "$$tmp" "$${FILE:-bench/arena/paired.json}"; exit ;; \
		verify-archive) $(STANDINGS) --verify-paired "$$tmp" "$${FILE:-bench/arena/paired-archive.json}"; exit ;; \
	esac; \
	file=bench/arena/$(ARENA_REPORT); if test -f "$(OUT)/$(ARENA_REPORT)"; then file=$(OUT)/$(ARENA_REPORT); fi; \
	$(STANDINGS) --delta "$$tmp" "$${FILE:-$$file}"

.PHONY: storage-controls
storage-controls: $(LAB)
	@sh bench/arena/storage.sh

.PHONY: entry
entry:
	@sh bench/arena/entry.sh

export CORPUS_DIR LEAN_ARENA_BIN
LIBRARIES := cedar con-leche cslib mathlib navier-stokes-euler
.PHONY: prepare-math prepare-navier
prepare-navier:
	@sh bench/arena/library.sh --prepare navier-stokes-euler
prepare-math:
	@sh bench/arena/library.sh --prepare cslib mathlib
.PHONY: corpus coverage local-table bottleneck memory-table export-corpus reachability $(LIBRARIES)
export-corpus:
	@sh bench/arena/export.sh

reachability: $(EXPORT)
corpus reachability $(LIBRARIES): local-inputs peers $(STANDINGS)
	@set -eu; mkdir -p $(OUT); stage=$$(mktemp -d .build/arena-corpus.XXXXXXXX); \
	trap 'rm -rf "$$stage"' EXIT; \
	file=$${FILE:-$(OUT)/results.json}; if test -z "$${FILE:-}" && ! test -f "$$file"; then \
	    file="$$stage/results.json"; \
	    curl -fsSL --retry 2 --max-time 90 --max-filesize 67108864 'https://arena.lean-lang.org/results.json' -o "$$file"; \
	fi; \
	input=$${CORPUS_DIR:-.build/arena-extended}; dest=$(OUT); \
	if test "$@" = reachability; then \
	    sh bench/arena/reachability.sh >&2; input=.build/arena-reach; dest=$(OUT)/reachability; \
	elif test "$@" != corpus; then \
	    input="$$stage/inputs"; dest=$(OUT)/$@; sh bench/arena/library.sh "$@" "$$input" >&2; \
	fi; \
	if test -f "$$input/good/init.ndjson.gz"; then \
	    mkdir -p "$$stage/inputs/good/perf"; \
	    for module in init std perf/grind-ring-5 perf/unit-like-eta-fail; do \
	        name="good/$$module.ndjson"; \
	        gzip -dc "$$input/$$name.gz" > "$$stage/inputs/$$name"; \
	        printf '%s\n' "$$name" >> "$$stage/inputs/list"; \
	    done; \
	    cmp "$$input/list" "$$stage/inputs/list"; input="$$stage/inputs"; \
	fi; \
	$(STANDINGS) --corpus "$$file" "$$input" "$$stage"; \
	mkdir -p "$$dest"; mv "$$stage"/corpus* "$$dest"/

coverage local-table bottleneck memory-table: $(STANDINGS)
	@$(STANDINGS) --$@ "$${CORPUS_DIR:-bench/arena}"

.PHONY: submission
export PR EXPECTED_HEAD
submission: $(STANDINGS)
	@set -eu; dir=$$(mktemp -d .build/submission.XXXXXXXX); trap 'rm -rf "$$dir"' EXIT; \
	$(STANDINGS) --submission "$${PR:-696}" "$$dir" "$${EXPECTED_HEAD:-}"

.PHONY: copy-check
.build/copy-check/sha256: $(SOURCES) $(BLOOD) $(KERNEL) bench/arena/copy.sh bench/arena/copy_audit.blood
	@sh bench/arena/copy.sh build

ifeq ($(FILE),)
copy-check: $(GOLD)
endif
copy-check: .build/copy-check/sha256
	@sh bench/arena/copy.sh

PHASES := .build/blood-lean-phases
$(PHASES): $(SOURCES) $(BLOOD) $(KERNEL) bench/arena/Makefile bench/arena/phases.blood bench/arena/trace.blood bench/arena/layout.blood
	@set -eu; root=$$PWD; mkdir -p .build; temp=$$(mktemp -d .build/phases.XXXXXXXX); \
	trap 'rm -rf "$$temp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$temp/"; \
	cp bench/arena/phases.blood bench/arena/trace.blood bench/arena/layout.blood "$$temp/src/"; \
	(cd "$$temp" && "$$root/$(BLOOD)" build blood_lean.phases.main $(FLAGS) -o "$$root/$@") >&2

.PHONY: phases layout memory readers cost cost-table
cost-table: $(STANDINGS)
	@$(STANDINGS) --cost-table bench/arena
export SUITE
memory: local-inputs peers $(STANDINGS)
readers cost: $(STANDINGS)
phases layout readers cost: $(PHASES)
phases layout memory readers cost:
	@set -eu; stage=$$(mktemp -d .build/arena-phases.XXXXXXXX); trap 'rm -rf "$$stage"' EXIT; \
	suite=$${SUITE:-cslib}; \
	sha=$$(jq -er --arg n "$$suite" '.missing[] | select(.name == $$n) | .sha256' bench/standings.json); \
	input=$$stage; \
	if test "$$suite" = reachability; then \
	    $(MAKE) -s $(EXPORT) >&2; sh bench/arena/reachability.sh >&2; input=.build/arena-reach; \
	else sh bench/arena/library.sh "$$suite" "$$stage" >&2; fi; \
	if test "$@" = memory; then \
	    $(STANDINGS) --memory "bench/arena/$$suite/corpus.json" "$$input/good/$$suite.ndjson"; \
	elif test "$@" = readers || test "$@" = cost; then \
	    $(STANDINGS) --$@ "$$input/good/$$suite.ndjson" "$$sha"; \
	else $(PHASES) $(if $(filter layout,$@),--layout,) "$$input/good/$$suite.ndjson" "$$sha"; fi

.PHONY: layout-archive verify-layout
layout-archive: $(PHASES) .build/arena-2027-01-01/sha256
	@$(PHASES) --layout-archive

verify-layout: $(PHASES) .build/arena-2027-01-01/sha256
	@$(PHASES) --layout-archive | cmp - bench/arena/layout.json

.PHONY: pgo replay-pgo pgo-table verify-pgo
pgo-table: $(STANDINGS)
	@$(STANDINGS) --pgo-table "$${FILE:-bench/arena/replay-pgo.json}"
verify-pgo: $(STANDINGS)
	@$(STANDINGS) --pgo-table "$${FILE:-bench/arena/replay-pgo.json}" | cmp - bench/arena/pgo.tsv

PGO := .build/arena-pgo
$(PGO)/sha256: $(SOURCES) $(BLOOD) $(KERNEL) $(GOLD) bench/arena/Makefile
	@set -eu; test "$$(uname -sm)" = "Darwin arm64"; \
	tmp=$$(mktemp -d .build/arena-pgo.XXXXXXXX); trap 'rm -rf "$$tmp"' EXIT; \
	(cd .build/golden && shasum -a 256 -c -s sha256); \
	mkdir -p "$$tmp/raw" $(PGO); \
	$(BLOOD) build blood_lean.arena.main $(FLAGS) --pgo generate="$$PWD/$$tmp/raw" -o "$$tmp/train" >&2; \
	LLVM_PROFILE_FILE="$$PWD/$$tmp/raw/kernel.profraw" "$$tmp/train" .build/golden/kernel.ndjson; \
	xcrun llvm-profdata merge -o "$$tmp/kernel.profdata" "$$tmp/raw/kernel.profraw"; \
	$(BLOOD) build blood_lean.arena.main $(FLAGS) --pgo use="$$PWD/$$tmp/kernel.profdata" -o "$$tmp/kernel" >&2; \
	"$$tmp/kernel" .build/golden/kernel.ndjson; \
	(cd .build/golden && shasum -a 256 -c -s sha256); \
	mv "$$tmp/kernel" $(PGO)/kernel; \
	shasum -a 256 $(PGO)/kernel .build/golden/kernel.ndjson > "$$tmp/sha256"; mv "$$tmp/sha256" "$@"

pgo: $(PGO)/sha256
	@shasum -a 256 -c -s $(PGO)/sha256
	@printf '%s\n' '$(PGO)/kernel' >&2

replay-pgo: pgo
.PHONY: replay replay-merged replay-archive replay-inputs
replay-inputs: $(EXPORT)
	@set -eu; dir=$$(mktemp -d .build/replay-input.XXXXXXXX); trap 'rm -rf "$$dir"' EXIT; \
	if ! test -f .build/arena-extended/list; then sh bench/arena/export.sh >&2; fi; \
	sh bench/arena/reachability.sh >&2; \
	for module in cedar con-leche; do \
	    if ! test -f .build/arena-library/good/$$module.ndjson.gz; then \
	        sh bench/arena/library.sh "$$module" "$$dir" >&2; rm "$$dir/good/$$module.ndjson"; \
	    fi; \
	done; \
	if ! test -f .build/arena-library/good/cslib.ndjson.zst || ! test -f .build/arena-library/good/mathlib.ndjson.zst; then \
	    sh bench/arena/library.sh --prepare cslib mathlib >&2; \
	fi; \
	if ! test -f .build/arena-library/good/navier-stokes-euler.ndjson.zst; then \
	    sh bench/arena/library.sh --prepare navier-stokes-euler >&2; \
	fi

replay replay-merged replay-pgo: replay-inputs
replay replay-merged replay-archive replay-pgo: local-inputs $(STANDINGS)
	@sh bench/arena/replay.sh "$(STANDINGS)" "$@"

.PHONY: index verify-index index-time
.build/arena-index/sha256: $(SOURCES) $(BLOOD) $(KERNEL) bench/arena/index.sh bench/arena/index.patch bench/arena/copy_audit.blood
	@sh bench/arena/index.sh

index-time: $(ARENA_BIN) $(if $(FILE),,$(GOLD))
index: $(if $(FILE),,.build/arena-2027-01-01/sha256)
verify-index: .build/arena-2027-01-01/sha256
index verify-index index-time: .build/arena-index/sha256 $(STANDINGS)
	@set -eu; dir=$$(mktemp -d .build/arena-audit.XXXXXXXX); trap 'rm -rf "$$dir"' EXIT; \
	(cd .build/arena-index && shasum -a 256 -c -s sha256); \
	if test "$@" = verify-index; then $(STANDINGS) --index "$$dir" "" | cmp - bench/arena/index.json; \
	elif test "$@" = index-time; then $(STANDINGS) --index-time "$$dir" "$${FILE:-.build/golden/kernel.ndjson}"; \
	else $(STANDINGS) --index "$$dir" "$${FILE:-}"; fi

.PHONY: nightly verify-nightly
export LEAN_439_BIN
nightly verify-nightly: $(LAB) $(ARENA_BIN) $(STANDINGS)
	@set -eu; if test "$@" = nightly; then sh bench/arena/nightly.sh "$(STANDINGS)"; \
	else sh bench/arena/nightly.sh "$(STANDINGS)" | cmp - bench/arena/nightly.json; fi

.PHONY: published verify-published
published verify-published: $(STANDINGS) .build/arena-2027-01-01/sha256
	@set -eu; dir=$$(mktemp -d .build/published.XXXXXXXX); trap 'rm -rf "$$dir"' EXIT; \
	input=$${FILE:-}; cache=.build/arena-published; \
	if test "$@" = verify-published && test -z "$$input" && test -s "$$cache/results.json"; then input=$$cache/results.json; fi; \
	if test -z "$$input"; then \
		curl -qfsSL --retry 2 --max-time 90 --max-filesize 67108864 https://arena.lean-lang.org/results.json -o "$$dir/results.json"; \
	else cp "$$input" "$$dir/results.json"; fi; \
	$(STANDINGS) --published "$$dir/results.json" "$$dir/published.tsv" > "$$dir/published.json"; \
	if test "$@" = verify-published; then \
		cmp "$$dir/published.json" bench/arena/published.json; cmp "$$dir/published.tsv" bench/arena/published.tsv; \
	else \
		mkdir -p "$$cache"; mv "$$dir/results.json" "$$cache/"; mv "$$dir"/published.* bench/arena/; cat bench/arena/published.json; \
	fi

LIBRARY_BASE := 00666b3daee5e6b97d68873644e1ad6bd6cf294f
.PHONY: library-delta verify-library-delta paired-library verify-library
paired-library: $(ARENA_BIN) $(if $(filter-out reachability,$(SUITE)),,$(EXPORT))
library-delta verify-library-delta paired-library verify-library: $(STANDINGS)
	@set -eu; stage=$$(mktemp -d .build/library-delta.XXXXXXXX); trap 'rm -rf "$$stage"' EXIT; \
	base=.; if ! git cat-file -e "$(LIBRARY_BASE)^{commit}" 2>/dev/null; then \
	    base=$$stage/history; git init -q "$$base"; \
	    git -C "$$base" fetch -q --depth 1 https://github.com/kimjooyoon/blood-lean.git "$(LIBRARY_BASE)"; \
	    test "$$(git -C "$$base" rev-parse FETCH_HEAD)" = "$(LIBRARY_BASE)"; \
	fi; \
	for n in reachability $(LIBRARIES); do \
	    git -C "$$base" show "$(LIBRARY_BASE):bench/arena/$$n/corpus.json" > "$$stage/$$n.json"; \
	done; \
	if test "$@" = paired-library || test "$@" = verify-library; then \
	    n=$${SUITE:-reachability}; case " reachability $(LIBRARIES) " in *" $$n "*) ;; *) exit 2 ;; esac; \
	    if test "$@" = paired-library; then sh bench/arena/paired.sh "$@" "$(LIBRARY_BASE)" "$$stage/$$n.json" "$(STANDINGS)"; \
	    else $(STANDINGS) --verify-paired "$$stage/$$n.json" "$${FILE:-bench/arena/$$n/paired.json}"; fi; exit; \
	fi; \
	$(STANDINGS) --library-delta "$$stage" "$(LIBRARY_BASE)" >"$$stage/delta.tsv"; \
	if test "$@" = library-delta; then cat "$$stage/delta.tsv"; else cmp "$$stage/delta.tsv" bench/arena/library-delta.tsv; fi

.PHONY: width-controls verify-width-controls width-audit
width-audit: $(STANDINGS)
	@set -eu; dir=$$(mktemp -d .build/audit-width.XXXXXXXX); trap 'rm -rf "$$dir"' EXIT; \
	$(STANDINGS) --width-audit "$$dir"

verify-width-controls: width-audit
width-controls verify-width-controls: $(STANDINGS) $(PHASES) $(REF) $(EXPORT) $(ARENA_BIN)
	@$(MAKE) -s -f bench/width/Makefile width >&2
	@set -eu; dir=$$(mktemp -d .build/arena-width/check.XXXXXXXX); trap 'rm -rf "$$dir"' EXIT; \
	test "$$(df -k . | awk 'END{print $$4}')" -gt 2097152; \
	$(STANDINGS) --width-controls "$$dir" > "$$dir/evidence"; \
	if test "$@" = verify-width-controls; then cmp "$$dir/evidence" bench/width/controls.json; \
	else cat "$$dir/evidence"; fi
