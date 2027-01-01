export PATH := $(CURDIR)/.tools/blood:$(PATH)
BIN := .build/blood-lean
BLOOD := .tools/blood/blood
KERNEL := vendor/leaner/package.blood
EXPORT := .lake/build/bin/blood-lean-export
SOURCES := $(wildcard src/*.blood) package.blood package.lock workspace.blood

.PHONY: all bootstrap export smoke test wtn bench
all: $(BIN)

bootstrap: $(BLOOD) $(KERNEL)

$(BLOOD):
	sh scripts/blood.sh

$(KERNEL): scripts/kernel.sh
	sh scripts/kernel.sh
	touch $@

$(BIN): $(SOURCES) $(BLOOD) $(KERNEL)
	mkdir -p .build
	blood build --release --opt 3 --offline -o $@

export: $(EXPORT)

$(EXPORT): lake-manifest.json lakefile.toml lean-toolchain ExportRoots.lean
	lake build blood-lean-export
	touch $@

smoke: $(BIN)
	python3 tests/smoke.py

test: smoke export
	python3 tests/differential.py
	$(BIN) verify tests/Laws.lean BL.eliminate BL.round BL.negate

wtn: $(BIN) export
	python3 tests/wtn.py

bench: $(BIN)
	python3 bench/run.py --min-speedup 1000 > .build/results.json
	cp .build/results.json bench/results.json
