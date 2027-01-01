include bench/arena/Makefile

RD := bench/round
RB := .build/round
ROUND_DEPS := $(SOURCES) $(KERNEL) $(BLOOD) bench/arena/build.sh $(RD)/profile.sh $(RD)/Golden.ndjson.gz

$(RB)/arena: $(ROUND_DEPS)
	@sh bench/arena/build.sh pgo >&2

$(RB)/compare: $(ROUND_DEPS) $(RD)/Makefile $(wildcard $(RD)/*.blood) $(wildcard bench/arena/*.blood)
	@set -eu; mkdir -p $(RB); root=$$PWD; tmp=$$(mktemp -d $(RB)/compare.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	cp bench/arena/*.blood $(RD)/*.blood "$$tmp/src/"; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build blood_lean.round.main --release --opt 1 --offline -o compare) >&2; \
	mv "$$tmp/compare" "$@"

.PHONY: round-compare round-table round-fixture verify-round
round-compare: $(RB)/arena $(RB)/compare
	@sh $(RD)/compare.sh

round-table: $(RB)/compare
	@$(RB)/compare table "$${FILE:-$(RD)/samples.json}"

round-fixture: $(GOLD)
	@gzip -dc $(RD)/Golden.ndjson.gz | cmp - .build/golden/kernel.ndjson
	@printf '%s  %s\n' "$$(jq -er .source_sha256 $(RD)/training.json)" tests/Golden.lean | shasum -a 256 -c -s

verify-round: $(RB)/compare
	@set -eu; tmp=$$(mktemp -d $(RB)/tests.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(RB)/compare table $(RD)/samples.json > "$$tmp/rows"; cmp "$$tmp/rows" $(RD)/metrics.tsv; \
	for mutation in '.[0].native.wall_ns+=1' '.[1].trained.samples.exit[1]=1' '.[0].sha256=.[1].sha256' '.[0].trained.sha256=.[0].native.sha256' '.[2].trained.footprints=[]' '.[3]=.[0]' '.[0].retired_ratio=1'; do \
	    jq -c "$$mutation" $(RD)/samples.json > "$$tmp/bad"; \
	    rc=0; $(RB)/compare table "$$tmp/bad" > "$$tmp/out" 2> "$$tmp/err" || rc=$$?; \
	    test "$$rc" = 1; test ! -s "$$tmp/out"; grep -Eq '^(profile_|round_)' "$$tmp/err"; \
	done; \
	(cd $(RD) && shasum -a 256 -c -s sha256)

.PHONY: round-ci round-ci-table verify-round-ci
round-ci: $(RB)/compare
	@sh $(RD)/ci.sh

round-ci-table: $(RB)/compare
	@$(RB)/compare ci-table "$${FILE:-$(RD)/ci.json}"

verify-round-ci: $(RB)/compare
	@set -eu; tmp=$$(mktemp -d $(RB)/results.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(RB)/compare ci-table $(RD)/ci.json > "$$tmp/rows"; cmp "$$tmp/rows" $(RD)/ci.tsv; \
	for mutation in '.mathlib=true' '.wins+=1' '.new_instructions+=1' '.cases[1]=.cases[0]' '.correct[1]=9999' \
	        '.cases[0].before=0' '.runs[0]=.runs[1]' '.cases[0].name="mathlib"' '.cases[0].new_ns+=1'; do \
	    jq -c "$$mutation" $(RD)/ci.json > "$$tmp/bad"; \
	    rc=0; $(RB)/compare ci-table "$$tmp/bad" > "$$tmp/out" 2> "$$tmp/err" || rc=$$?; \
	    test "$$rc" = 1; test ! -s "$$tmp/out"; grep -Eq '^ci_' "$$tmp/err"; \
	done
