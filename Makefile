BIN := .build/blood-lean
LAB := .build/blood-lean-lab
FAST := .build/blood-lean-test
ARENA_BIN := .build/blood-lean-arena
BLOCKS := .build/blocks.ndjson
CATEGORIES := .build/categories.json
GOLD := .build/golden/sha256
STEPS := .build/step-tests/sha256
SURFACE := .build/surface/sha256
TUTORIAL := .build/arena-2026-12/sha256
CATEGORY ?= term
ROUTE ?= all
VIEW ?= remaining
OFFSET ?= 0
WORKERS ?= 8
MASK ?= 0
export CATEGORY ROUTE OFFSET VIEW QUERY CORPUS TARGET DONOR WORKERS MASK
BLOOD := .tools/blood/blood
KERNEL := vendor/leaner/package.blood
EXPORT := .lake/build/bin/blood-lean-export
REF := .lake/build/bin/kernel-ref
LAKE := lake-manifest.json lakefile.toml lean-toolchain
SOURCES := $(wildcard src/*.blood) package.blood package.lock workspace.blood Makefile
FLAGS := --release --opt 3 --lto full --offline
DIST := .build/blood-lean-macos-arm64

.PHONY: pins elimination schedule schedule-all schedule-case arena-local block block-list blocks blocks-public blocks-wtn contexts semantics semantics-wtn transfer corpus-checks links steps step categories category frames memo storage surface discover witnesses witness golden unit case syntax conformance all bootstrap export smoke test wtn bench kernel-bench kernel-gate agent-gate report dist
all: $(BIN)

bootstrap: $(BLOOD) $(KERNEL)

$(BLOOD): scripts/blood.sh
	@test -x $@ || sh scripts/blood.sh >&2

$(KERNEL): scripts/kernel.sh scripts/arm64.patch scripts/lanes.blood scripts/joint.blood scripts/restore.blood scripts/preludes.blood scripts/branches.blood scripts/depth.blood scripts/retained.blood scripts/storage.blood
	sh scripts/kernel.sh >&2
	touch $@

$(BIN): $(SOURCES) $(BLOOD) $(KERNEL)
	mkdir -p .build
	$(BLOOD) build $(FLAGS) -o $@ >&2

$(LAB): $(BIN) $(SOURCES)
	$(BLOOD) build blood_lean.lab.main $(FLAGS) -o $@ >&2

$(FAST): $(SOURCES) $(BLOOD) $(KERNEL)
	mkdir -p .build
	$(BLOOD) build blood_lean.lab.main --release --opt 1 --offline -o $@ >&2

$(ARENA_BIN): $(SOURCES) $(BLOOD) $(KERNEL)
	mkdir -p .build
	$(BLOOD) build blood_lean.arena.main $(FLAGS) -o $@ >&2

arena-local: $(ARENA_BIN) $(LAB) .build/arena-2027-01-01/sha256
	$(LAB) arena-local

$(BLOCKS): tests/Blocks.lean $(EXPORT)
	@set -eu; mkdir -p .build; tmp=$$(mktemp .build/blocks.XXXXXXXX); trap 'rm -f "$$tmp"' EXIT; env -u LEAN_PATH $(EXPORT) --blocks > "$$tmp"; mv "$$tmp" $@

schedule-all: $(FAST) $(BIN) corpus-checks
	$(FAST) schedule all

ifneq ($(filter Chain Budget,$(CORPUS)),)
schedule schedule-case: $(BIN) $(EXPORT)
else ifeq ($(CORPUS),surface)
schedule schedule-case: $(SURFACE)
else ifeq ($(CORPUS),step-tests)
schedule schedule-case: $(STEPS)
else
schedule schedule-case: $(GOLD)
endif

schedule: $(FAST)
	$(FAST) schedule "$${CORPUS:-golden}"

schedule-case: $(FAST)
	$(FAST) schedule-case "$${CORPUS:-golden}" "$${WORKERS}" "$${MASK}"

blocks: $(FAST) $(BLOCKS) $(REF)
	$(FAST) blocks blocks

blocks-public: $(FAST) corpus-checks
	$(FAST) blocks public

blocks-wtn: $(FAST) $(BIN) $(BLOCKS) $(REF)
	$(FAST) blocks wtn

ifneq ($(filter Chain Budget,$(CORPUS)),)
block block-list: $(BIN)
endif
ifneq ($(filter golden surface step-tests,$(CORPUS)),)
block block-list: corpus-checks
endif

block block-list: $(FAST) $(BLOCKS) $(REF)
	$(FAST) $@ "$${CORPUS}" "$${QUERY}" "$${OFFSET}"

$(CATEGORIES): tests/fixtures/categories.ndjson $(EXPORT)
	@set -eu; mkdir -p .build; tmp=$$(mktemp .build/categories.XXXXXXXX); trap 'rm -f "$$tmp"' EXIT; env -u LEAN_PATH $(EXPORT) --categories 0 > "$$tmp"; mv "$$tmp" $@

$(GOLD): scripts/golden.sh tests/Golden.lean tests/fixtures/syntax.json $(EXPORT) $(REF)
	sh scripts/golden.sh

$(STEPS): scripts/steps.sh tests/Steps.lean tests/fixtures/step_controls.ndjson tests/fixtures/steps.sha256 $(EXPORT) $(REF)
	sh scripts/steps.sh

$(SURFACE): scripts/surface.sh tests/Surface.lean tests/fixtures/surface.json tests/fixtures/diagnostics.ndjson tests/fixtures/parser.ndjson $(EXPORT) $(REF)
	sh scripts/surface.sh

.build/arena-%/sha256: scripts/arena.sh
	sh scripts/arena.sh "$*"

categories: $(FAST) $(CATEGORIES)
	$(FAST) categories

category: $(FAST) $(EXPORT)
	$(FAST) category "$${QUERY}"

pins: $(FAST) $(GOLD) .build/arena-2027-01-01/sha256
	$(FAST) pins

elimination: $(LAB) $(EXPORT) $(REF)
	$(LAB) elimination

frames: $(FAST)
	$(FAST) frames

storage: $(FAST)
	$(FAST) storage

memo: $(FAST)
	$(FAST) memo

golden: $(FAST) $(GOLD) $(TUTORIAL)
	cd .build/golden && shasum -a 256 -c -s sha256
	$(FAST) golden

discover: $(FAST) $(GOLD)
	$(FAST) discover > .build/witnesses.json
	cmp tests/fixtures/witnesses.json .build/witnesses.json

witnesses: $(FAST) $(GOLD)
	cd .build/golden && shasum -a 256 -c -s sha256
	$(FAST) witnesses

witness: $(FAST) $(EXPORT) $(REF)
	$(FAST) witness "$${QUERY}"

surface: $(FAST) $(GOLD) $(SURFACE)
	shasum -a 256 -c -s .build/surface/inputs
	cd .build/surface && shasum -a 256 -c -s sha256
	$(FAST) surface

corpus-checks: $(BLOCKS) $(GOLD) $(SURFACE) $(STEPS)
	shasum -a 256 -c -s .build/step-tests/inputs .build/surface/inputs
	cd .build/golden && shasum -a 256 -c -s sha256
	cd .build/surface && shasum -a 256 -c -s sha256
	cd .build/step-tests && shasum -a 256 -c -s sha256

semantics: $(FAST) corpus-checks
	$(FAST) semantics public

semantics-wtn: $(FAST) $(BIN) corpus-checks
	$(FAST) semantics all

contexts: $(FAST) $(BIN) $(EXPORT) $(REF)
	$(FAST) contexts

ifneq ($(filter Chain Budget,$(CORPUS)),)
transfer: $(BIN)
endif

transfer: $(FAST) corpus-checks
	$(FAST) transfer "$${CORPUS}" "$${TARGET}" "$${DONOR}"

links: $(FAST) $(CATEGORIES) corpus-checks
	$(FAST) links

steps: $(FAST) $(STEPS)
	shasum -a 256 -c -s .build/step-tests/inputs
	cd .build/step-tests && shasum -a 256 -c -s sha256
	$(FAST) steps

step: $(FAST) $(STEPS)
	shasum -a 256 -c -s .build/step-tests/inputs
	cd .build/step-tests && shasum -a 256 -c -s sha256
	$(FAST) step "$${QUERY}"

unit: $(FAST) corpus-checks
	$(FAST) unit "$${QUERY}"

case: $(FAST) $(TUTORIAL)
	$(FAST) case "$(ID)"

ifeq ($(filter command term tactic,$(CATEGORY)),)
ifeq ($(filter parser lexical direct,$(VIEW)),)
syntax: $(STEPS) $(SURFACE)
endif
endif

syntax: $(FAST) $(GOLD) $(CATEGORIES)
	$(FAST) syntax "$${CATEGORY}" "$${OFFSET}" "$${ROUTE}" "$${VIEW}"

conformance: .build/arena-2027-01-01/sha256 $(LAB) $(EXPORT) $(REF) $(CATEGORIES) corpus-checks $(TUTORIAL) .build/arena-2026-09/sha256
	$(LAB) semantics public > .build/semantics-public.json
	$(LAB) conformance > .build/conformance.json
	cp .build/conformance.json bench/conformance.json

export: $(EXPORT)

$(EXPORT): $(LAKE) ExportRoots.lean
	lake build blood-lean-export >&2
	touch $@

$(REF): $(LAKE) KernelRef.lean
	lake build kernel-ref >&2
	touch $@

smoke: $(LAB)
	$(LAB) smoke

test: smoke $(CATEGORIES) corpus-checks $(TUTORIAL) export $(REF)
	$(BLOOD) test --release --offline
	$(LAB) blocks blocks
	$(LAB) schedule golden
	$(BIN) replay $(BLOCKS) Blocks.keep Blocks.reduce
	$(LAB) categories
	$(LAB) golden
	$(LAB) surface
	$(LAB) steps
	$(LAB) test
	$(LAB) elimination
	$(BIN) verify tests/Laws.lean BL.eliminate BL.round BL.negate
	$(BIN) verify tests/Golden.lean Golden.branch.node 'Golden.«branch.node»' 'Golden.«증명 이름»' 'Golden.«123»'

wtn: $(LAB) $(EXPORT) $(REF) $(GOLD)
	$(LAB) wtn

bench: $(LAB)
	$(LAB) bench > .build/results.json
	cp .build/results.json bench/results.json

kernel-bench: $(LAB) $(EXPORT) $(REF) corpus-checks $(TUTORIAL)
	$(LAB) golden > .build/golden-result.json
	$(LAB) kernel > .build/kernel.json
	cp .build/scheduling.json .build/blocks.json .build/contexts.json .build/semantics.json .build/kernel.json bench/

report: $(LAB)
	$(LAB) report bench/kernel.json

agent-gate: kernel-bench
	$(LAB) agent-gate .build/kernel.json

kernel-gate: kernel-bench
	$(LAB) gate .build/kernel.json

dist: smoke
	test "$$(uname -sm)" = "Darwin arm64"
	mkdir -p $(DIST)/licenses
	cp $(BIN) $(DIST)/blood-lean
	cp LICENSE $(DIST)/
	cp vendor/leaner/LICENSE $(DIST)/licenses/leaner
	cp .tools/blood/LICENSE $(DIST)/licenses/blood
	cp .tools/blood/UNICODE-LICENSE.txt $(DIST)/licenses/unicode
	cp .tools/blood/THIRD-PARTY-NOTICES.md $(DIST)/licenses/notices
	$(BIN) graph distribution > $(DIST)/manifest.json
	COPYFILE_DISABLE=1 tar -C $(DIST) -czf $(DIST).tar.gz blood-lean LICENSE licenses manifest.json
	cd .build && shasum -a 256 blood-lean-macos-arm64.tar.gz > blood-lean-macos-arm64.tar.gz.sha256
