include Makefile

FOCUS := .build/blood-lean-focus
export FILE
.PHONY: focus sample

$(FOCUS): $(BLOOD) $(KERNEL) $(SOURCES) bench/focus/Makefile $(wildcard bench/focus/*.blood)
	@set -eu; root=$$PWD; mkdir -p .build; temp=$$(mktemp -d .build/focus.XXXXXXXX); \
	trap 'rm -rf "$$temp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$temp/"; \
	cp bench/focus/isolated.blood "$$temp/vendor/leaner/src/"; \
	cp bench/focus/entry.blood bench/focus/probe.blood "$$temp/src/"; \
	(cd "$$temp" && "$$root/$(BLOOD)" build blood_lean.focus.main $(FLAGS) --symbols -o "$$root/$@") >&2

focus: $(FOCUS)
	@$(FOCUS) "$$FILE"

sample: $(FOCUS)
	@sh bench/focus/sample.sh "$(FOCUS)" "$$FILE"
