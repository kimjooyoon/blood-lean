include Makefile

STANDINGS := .build/blood-lean-standings
export FILE
.PHONY: standings controls
$(STANDINGS): $(SOURCES) $(BLOOD) $(KERNEL) bench/arena/Makefile $(wildcard bench/arena/*.blood)
	@set -eu; root=$$PWD; mkdir -p .build; temp=$$(mktemp -d .build/standings.XXXXXXXX); \
	trap 'rm -rf "$$temp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$temp/"; \
	cp bench/arena/*.blood "$$temp/src/"; \
	(cd "$$temp" && "$$root/$(BLOOD)" build blood_lean.standings.main --release --opt 1 --offline -o "$$root/$@") >&2

standings: $(STANDINGS) .build/arena-2027-01-01/sha256
	@set -eu; if test -n "$$FILE"; then exec $(STANDINGS) "$$FILE"; fi; \
	temp=$$(mktemp .build/arena-results.XXXXXXXX); trap 'rm -f "$$temp"' EXIT; \
	curl -fsSL --retry 2 --max-time 90 --max-filesize 67108864 'https://arena.lean-lang.org/results.json' -o "$$temp"; \
	$(STANDINGS) "$$temp"

controls: $(STANDINGS)
	@$(STANDINGS) --controls
