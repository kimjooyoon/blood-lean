include Makefile

.PHONY: indirect faults

indirect: $(LAB) $(EXPORT) $(REF)
	@set -eu; temp=$$(mktemp -d .build/indirect.XXXXXXXX); trap 'rm -rf "$$temp"' EXIT; \
	src=bench/elimination/Indirect.lean; f="$$temp/input.ndjson"; \
	set -- $$(awk '$$1=="theorem" {print "Indirect." $$2}' "$$src"); test "$$#" -eq 7; \
	$(BIN) pack "$$src" "$$f" "$$@" > "$$temp/pack"; \
	$(REF) --witnesses "$$f" "$$@" > "$$temp/oracle"; \
	$(LAB) branches "$$f" > "$$temp/default"; $(LAB) branches "$$f" --serial > "$$temp/serial"; \
	cmp "$$temp/default" "$$temp/serial"; \
	jq -ces '.[0] as $$p | .[1] as $$o | .[2] as $$b | $$b.shadow as $$s | select($$p.status=="verified" and $$p.checked==$$o.checked and $$o.mutants==7 and $$o.checked==$$b.declarations and $$b.eager.fallback==0 and $$b.lazy.fallback==0 and $$s.fallback==0 and $$s.extended>$$s.inlined and $$s.max_extra==2 and $$s.confirmed==$$s.projected and $$s.compared==$$s.fired) | {lean:$$o,blood:$$b,indirect_min:($$s.extended-$$s.inlined)}' "$$temp/pack" "$$temp/oracle" "$$temp/default"

faults: $(LAB) $(EXPORT)
	@set -eu; root=$$PWD; temp=$$(mktemp -d .build/faults.XXXXXXXX); trap 'rm -rf "$$temp"' EXIT; \
	src=tests/fixtures/Elimination.lean; f="$$temp/input.ndjson"; \
	set -- $$(awk '$$1=="theorem" {print "Elim." $$2}' "$$src"); test "$$#" -eq 24; \
	$(BIN) pack "$$src" "$$f" "$$@" > "$$temp/pack"; \
	$(LAB) branches "$$f" > "$$temp/healthy"; \
	cp -R src vendor package.blood package.lock workspace.blood "$$temp/"; \
	code=vendor/leaner/src/branches.blood; \
	for name in falseTwo linkFst falseCapture; do \
	   case "$$name" in \
	     falseTwo) edit='s/args\[j\], fr/args[extra - j - 1], fr/' ;; \
	     linkFst) edit='s/c.num_fields - target.b - 1/target.b/' ;; \
	     falseCapture) edit='s/let idx = extra + head.a.to_u64()/let idx = head.a.to_u64()/' ;; \
	   esac; \
	   sed "$$edit" "$$code" > "$$temp/$$code"; \
	   if cmp -s "$$code" "$$temp/$$code"; then exit 1; fi; \
	   (cd "$$temp"; "$$root/$(BLOOD)" build blood_lean.lab.main --release --opt 1 --offline -o broken) >&2; \
	   rc=0; "$$temp/broken" branches "$$f" > "$$temp/log" 2>&1 || rc=$$?; \
	   test "$$rc" -eq 1; grep -Fxq "\"BranchMismatch Elim.$$name\"" "$$temp/log"; \
	done; \
	$(LAB) branches "$$f" | cmp "$$temp/healthy" -; \
	printf '%s\n' '{"controls":3,"branch_mismatch":3,"healthy_unchanged":true}'
