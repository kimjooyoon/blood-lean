include Makefile

FRAMES := .build/blood-lean-frames
export FILE
.PHONY: spines

$(FRAMES): $(BLOOD) $(KERNEL) $(SOURCES) bench/frames/Makefile bench/frames/observe.sed $(wildcard bench/frames/*.blood)
	@set -eu; root=$$PWD; mkdir -p .build; temp=$$(mktemp -d .build/frames.XXXXXXXX); \
	trap 'rm -rf "$$temp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$temp/"; \
	sed -f bench/frames/observe.sed vendor/leaner/src/hc.blood > "$$temp/vendor/leaner/src/hc.blood"; \
	test "$$(grep -c 'if h.frames_probe.scalar { 0u8 }' "$$temp/vendor/leaner/src/hc.blood")" -eq 2; \
	grep -q 'h.frames_probe.scalar_apps += 1' "$$temp/vendor/leaner/src/hc.blood"; \
	grep -q 'h.observe_app(' "$$temp/vendor/leaner/src/hc.blood"; \
	cp bench/frames/compare.blood "$$temp/vendor/leaner/src/frame_comparison.blood"; \
	cp bench/frames/entry.blood bench/frames/query.blood "$$temp/src/"; \
	(cd "$$temp" && "$$root/$(BLOOD)" build blood_lean.frames.main --release --opt 1 --offline -o "$$root/$@") >&2

spines: $(FRAMES)
	@$(FRAMES) "$$FILE" "$$WORKERS"
