BIN := .build/blood-lean
LAB := .build/blood-lean-lab
BLOOD := .tools/blood/blood
KERNEL := vendor/leaner/package.blood
EXPORT := .lake/build/bin/blood-lean-export
REF := .lake/build/bin/kernel-ref
LAKE := lake-manifest.json lakefile.toml lean-toolchain
SOURCES := $(wildcard src/*.blood) package.blood package.lock workspace.blood Makefile
FLAGS := --release --opt 3 --lto full --offline
DIST := .build/blood-lean-macos-arm64

.PHONY: all bootstrap export smoke test wtn bench kernel-bench kernel-gate agent-gate report dist
all: $(BIN)

bootstrap: $(BLOOD) $(KERNEL)

$(BLOOD): scripts/blood.sh
	@test -x $@ || sh scripts/blood.sh

$(KERNEL): scripts/kernel.sh scripts/arm64.patch scripts/lanes.blood scripts/preludes.blood scripts/branches.blood
	sh scripts/kernel.sh
	touch $@

$(BIN): $(SOURCES) $(BLOOD) $(KERNEL)
	mkdir -p .build
	$(BLOOD) build $(FLAGS) -o $@

$(LAB): $(BIN) $(SOURCES)
	$(BLOOD) build blood_lean.lab.main $(FLAGS) -o $@

export: $(EXPORT)

$(EXPORT): $(LAKE) ExportRoots.lean
	lake build blood-lean-export
	touch $@

$(REF): $(LAKE) KernelRef.lean
	lake build kernel-ref
	touch $@

smoke: $(LAB)
	$(LAB) smoke

test: smoke export $(REF)
	$(BLOOD) test --release --offline
	$(LAB) test
	$(BIN) verify tests/Laws.lean BL.eliminate BL.round BL.negate

wtn: $(LAB) $(EXPORT) $(REF)
	$(LAB) wtn

bench: $(LAB)
	$(LAB) bench > .build/results.json
	cp .build/results.json bench/results.json

kernel-bench: $(LAB) $(EXPORT) $(REF)
	$(LAB) kernel > .build/kernel.json
	cp .build/kernel.json bench/kernel.json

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
