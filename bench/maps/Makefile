include Makefile

MAPS := .build/blood-lean-maps
export FILE
.PHONY: maps

$(MAPS): $(BLOOD) $(KERNEL) $(SOURCES) bench/maps/Makefile $(wildcard bench/maps/*.blood)
	@set -eu; root=$$PWD; mkdir -p .build; temp=$$(mktemp -d .build/maps.XXXXXXXX); \
	trap 'rm -rf "$$temp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$temp/"; \
	cp bench/maps/compare.blood "$$temp/vendor/leaner/src/map_comparison.blood"; \
	cp bench/maps/entry.blood bench/maps/query.blood "$$temp/src/"; \
	(cd "$$temp" && "$$root/$(BLOOD)" build blood_lean.maps.main --release --opt 1 --offline -o "$$root/$@") >&2

maps: $(MAPS)
	@$(MAPS) "$$FILE" "$$WORKERS"
