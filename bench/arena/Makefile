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

controls: $(STANDINGS)
	@$(STANDINGS) --controls

.PHONY: delta
ARENA_BASE := b0f0f1cff0c05f58e98ddcd3e70092304e57b323
ARENA_HASH := 6c3a6dbd8d3bd71829fe29f632ede9abab06647b797620eee51f67903395dc85
delta: $(STANDINGS)
	@set -eu; tmp=$$(mktemp .build/arena-baseline.XXXXXXXX); trap 'rm -f "$$tmp"' EXIT; \
	if git cat-file -e "$(ARENA_BASE):bench/arena/mac.json" 2>/dev/null; then \
		git show "$(ARENA_BASE):bench/arena/mac.json" >"$$tmp"; \
	else \
		curl -fsSL --max-filesize 8388608 --max-time 30 \
			https://raw.githubusercontent.com/kimjooyoon/blood-lean/$(ARENA_BASE)/bench/arena/mac.json -o "$$tmp"; \
	fi; \
	printf '%s  %s\n' "$(ARENA_HASH)" "$$tmp" | shasum -a 256 -c -s; \
	file=bench/arena/mac.json; if test -f "$(OUT)/mac.json"; then file=$(OUT)/mac.json; fi; \
	$(STANDINGS) --delta "$$tmp" "$${FILE:-$$file}"

.PHONY: storage-controls
storage-controls: $(LAB)
	@sh bench/arena/storage.sh

.PHONY: entry
entry:
	@sh bench/arena/entry.sh

export CORPUS_DIR LEAN_ARENA_BIN
.PHONY: corpus coverage export-corpus
export-corpus:
	@sh bench/arena/export.sh

corpus: local-inputs peers $(STANDINGS)
	@set -eu; mkdir -p $(OUT); stage=$$(mktemp -d .build/arena-corpus.XXXXXXXX); \
	trap 'rm -rf "$$stage"' EXIT; \
	file=$${FILE:-$(OUT)/results.json}; if test -z "$${FILE:-}" && ! test -f "$$file"; then \
	    file="$$stage/results.json"; \
	    curl -fsSL --retry 2 --max-time 90 --max-filesize 67108864 'https://arena.lean-lang.org/results.json' -o "$$file"; \
	fi; \
	input=$${CORPUS_DIR:-.build/arena-extended}; \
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
	mv "$$stage"/corpus* $(OUT)/

coverage: $(STANDINGS)
	@$(STANDINGS) --coverage "$${CORPUS_DIR:-bench/arena}"

.PHONY: submission
export PR
submission: $(STANDINGS)
	@set -eu; dir=$$(mktemp -d .build/submission.XXXXXXXX); trap 'rm -rf "$$dir"' EXIT; \
	$(STANDINGS) --submission "$${PR:-691}" "$$dir"
