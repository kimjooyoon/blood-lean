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
export PR
submission: $(STANDINGS)
	@set -eu; dir=$$(mktemp -d .build/submission.XXXXXXXX); trap 'rm -rf "$$dir"' EXIT; \
	$(STANDINGS) --submission "$${PR:-691}" "$$dir"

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

.PHONY: phases layout memory readers
export SUITE
memory: local-inputs peers $(STANDINGS)
readers: $(STANDINGS)
phases layout readers: $(PHASES)
phases layout memory readers:
	@set -eu; stage=$$(mktemp -d .build/arena-phases.XXXXXXXX); trap 'rm -rf "$$stage"' EXIT; \
	suite=$${SUITE:-cslib}; \
	sha=$$(jq -er --arg n "$$suite" '.missing[] | select(.name == $$n) | .sha256' bench/standings.json); \
	input=$$stage; \
	if test "$$suite" = reachability; then \
	    $(MAKE) -s $(EXPORT) >&2; sh bench/arena/reachability.sh >&2; input=.build/arena-reach; \
	else sh bench/arena/library.sh "$$suite" "$$stage" >&2; fi; \
	if test "$@" = memory; then \
	    $(STANDINGS) --memory "bench/arena/$$suite/corpus.json" "$$input/good/$$suite.ndjson"; \
	elif test "$@" = readers; then \
	    $(STANDINGS) --readers "$$input/good/$$suite.ndjson" "$$sha"; \
	else $(PHASES) $(if $(filter layout,$@),--layout,) "$$input/good/$$suite.ndjson" "$$sha"; fi

.PHONY: layout-archive verify-layout
layout-archive: $(PHASES) .build/arena-2027-01-01/sha256
	@$(PHASES) --layout-archive

verify-layout: $(PHASES) .build/arena-2027-01-01/sha256
	@$(PHASES) --layout-archive | cmp - bench/arena/layout.json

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

replay replay-merged: replay-inputs
replay replay-merged replay-archive: local-inputs $(STANDINGS)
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
