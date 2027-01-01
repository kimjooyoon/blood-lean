include Makefile

BS := bench/binders
BD := .build/binders
BD_SOURCES := $(wildcard $(BS)/*.blood) $(BS)/Oracle.lean $(BS)/Makefile
BD_PARSE := .lake/packages/lean4export/.lake/build/ir/Export/Parse.c.o.export
export KEY ID
.PHONY: binders binders-node binder-case binder-pack binders-run verify-binders
binders: $(BD)/check $(BD)/oracle

$(BD)/check: $(BLOOD) $(KERNEL) $(SOURCES) $(BD_SOURCES)
	@set -eu; root=$$PWD; mkdir -p $(BD); tmp=$$(mktemp -d $(BD)/build.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	cp $(BS)/inspect.blood "$$tmp/vendor/leaner/src/"; \
	cp $(filter-out $(BS)/inspect.blood,$(wildcard $(BS)/*.blood)) "$$tmp/src/"; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build blood_lean.binders.main --release --opt 1 --offline -o check) >&2; \
	mv "$$tmp/check" "$@"

$(BD)/oracle: $(BS)/Oracle.lean $(BS)/Makefile $(LAKE) $(REF)
	@set -eu; mkdir -p $(BD); tmp=$$(mktemp -d $(BD)/link.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	test -s $(BD_PARSE) || lake build kernel-ref >&2; \
	lake env lean -DwarningAsError=true -c "$$tmp/Oracle.c" $(BS)/Oracle.lean >&2; \
	lake env leanc -leanshared -Wl,-rpath,"$$(lean --print-prefix)/lib/lean" -O2 -o "$$tmp/oracle" "$$tmp/Oracle.c" $(BD_PARSE) >&2; \
	mv "$$tmp/oracle" "$@"

binders-node: $(BD)/check
	@$(BD)/check node "$${KEY:-root}"

binder-case: $(BD)/check
	@$(BD)/check case "$${ID:-0}"

binder-pack: $(BD)/check
	@$(BD)/check pack

binders-run verify-binders: binders $(ARENA_BIN)
	@set -eu; tmp=$$(mktemp -d $(BD)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(BD)/check verify "$$tmp" > "$$tmp/results"; \
	if test "$@" = verify-binders; then cmp "$$tmp/results" $(BS)/results.json; fi; \
	cat "$$tmp/results"

BD_SUBMITTED := 7dcca38378cc3c7acce8625c9ece306f94be1681
BD_SNAPSHOT := c6685e8bb0e1c6d368d36708b14fcda440ec6b01
BD_SEED := 04541933b054a695876291e812e30e75f63d9e4e0efd8a43da2d123ec21d2b9d
.PHONY: binder-versions verify-versions binder-cost
$(BD)/seed.ndjson:
	@set -eu; mkdir -p $(BD); tmp=$$(mktemp -d $(BD)/seed.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	if test -f .build/arena-439/let-slot-retry.ndjson; then cp .build/arena-439/let-slot-retry.ndjson "$$tmp/data"; \
	else curl -qfsSL --max-time 30 --max-filesize 131072 --retry 2 \
	  "https://raw.githubusercontent.com/leanprover/lean-kernel-arena/$(BD_SNAPSHOT)/tests/bugs/let-slot-retry.ndjson" -o "$$tmp/data"; fi; \
	printf '%s  %s\n' $(BD_SEED) "$$tmp/data" | shasum -a 256 -c -s; mv "$$tmp/data" "$@"

$(BD)/submitted: $(BLOOD) $(BS)/Makefile
	@set -eu; test "$$(uname -sm)" = "Darwin arm64"; root=$$PWD; mkdir -p $(BD); \
	tmp=$$(mktemp -d $(BD)/old.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; base=.; \
	if ! git cat-file -e '$(BD_SUBMITTED)^{commit}' 2>/dev/null; then \
	    base="$$tmp/repo"; git init -q "$$base"; \
	    git -C "$$base" fetch --depth 1 -q https://github.com/kimjooyoon/blood-lean.git $(BD_SUBMITTED); \
	    test "$$(git -C "$$base" rev-parse FETCH_HEAD)" = $(BD_SUBMITTED); \
	fi; \
	git -C "$$base" archive $(BD_SUBMITTED) src scripts bench/arena/build.sh Makefile package.blood package.lock workspace.blood > "$$tmp/src.tar"; \
	mkdir -p "$$tmp/pr/.tools"; tar -xf "$$tmp/src.tar" -C "$$tmp/pr"; ln -s "$$root/.tools/blood" "$$tmp/pr/.tools/blood"; \
	(cd "$$tmp/pr" && sh bench/arena/build.sh) >&2; \
	mv "$$tmp/pr/.build/blood-lean-arena" "$@"

binder-versions verify-versions: binders $(ARENA_BIN) $(BD)/seed.ndjson $(BD)/submitted
	@set -eu; tmp=$$(mktemp -d $(BD)/run.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(BD)/check versions "$$tmp" > "$$tmp/results"; \
	if test "$@" = verify-versions; then cmp "$$tmp/results" $(BS)/versions.json; fi; \
	cat "$$tmp/results"

binder-cost: $(BD)/check
	@$(BD)/check cost

.PHONY: binder-stats binder-bounded verify-binder-cost
binder-bounded: $(BD)/check
	@$(BD)/check bounded

verify-binder-cost: $(BD)/check
	@set -eu; stats=$$($(BD)/check stats); \
	printf '%s\n' "$$stats" | cmp - $(BS)/stats.json; printf '%s\n' "$$stats"

binder-stats: $(BD)/check
	@$(BD)/check stats
