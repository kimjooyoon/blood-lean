include Makefile

IDENTITY := .build/blood-lean-identity
.PHONY: identity

$(IDENTITY): $(BLOOD) $(KERNEL) $(SOURCES) bench/identity/Makefile $(wildcard bench/identity/*.blood)
	@set -eu; root=$$PWD; mkdir -p .build; temp=$$(mktemp -d .build/identity-src.XXXXXXXX); \
	trap 'rm -rf "$$temp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$temp/"; \
	cp bench/identity/*.blood "$$temp/src/"; \
	(cd "$$temp" && "$$root/$(BLOOD)" build blood_lean.identity.main --release --opt 1 --offline -o "$$root/$@") >&2

identity: $(IDENTITY) $(BIN) $(EXPORT) $(REF)
	@set -eu; temp=$$(mktemp -d .build/identity.XXXXXXXX); trap 'rm -rf "$$temp"' EXIT; \
	$(IDENTITY) "$$temp"

.PHONY: pair-memory
export BEFORE
pair-memory: $(IDENTITY) $(BIN) $(EXPORT)
	@set -eu; temp=$$(mktemp -d .build/pair-memory.XXXXXXXX); trap 'rm -rf "$$temp"' EXIT; \
	$(IDENTITY) "$$temp" --inputs; \
	for m in Chain Budget; do \
		for which in a b; do \
			want=$$(jq -er --arg m "$$m" --arg k "$$which" '.samples[]|select(.module==$$m)|if $$k=="a" then .reference_sha256 else .candidate_sha256 end' bench/identity.json); \
			printf '%s  %s\n' "$$want" "$$temp/$$m-$$which.ndjson" | shasum -a 256 -c -s; \
		done; \
		for n in 1 3 8; do for r in 1 2 3 4 5 6 7 8; do \
			case $$r in 1|3|5|7) order="before current";; *) order="current before";; esac; \
			for build in $$order; do \
				bin="$(BIN)"; if test "$$build" = before; then test -n "$$BEFORE" || continue; bin="$$BEFORE"; fi; \
				/usr/bin/time -l "$$bin" compare-set "$$temp/$$m-$$n.json" >"$$temp/output" 2>"$$temp/cost"; \
				jq -e --argjson n "$$n" '.status=="verified" and .pairs==$$n and .roots==$$n' "$$temp/output" >/dev/null; \
				awk -v m="$$m" -v n="$$n" -v r="$$r" -v b="$$build" '/maximum resident set size/{rss=$$1} /instructions retired/{ins=$$1} END{if(!rss||!ins)exit 1;printf "{\"module\":\"%s\",\"pairs\":%d,\"round\":%d,\"build\":\"%s\",\"peak_rss_bytes\":%s,\"retired\":%s}\n",m,n,r,b,rss,ins}' "$$temp/cost"; \
			done; \
		done; done; \
	done

.PHONY: identity-controls
identity-controls: $(IDENTITY) $(BIN) $(EXPORT) $(REF)
	@set -eu; root=$$PWD; temp=$$(mktemp -d .build/identity-controls.XXXXXXXX); trap 'rm -rf "$$temp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$temp/"; \
	cp bench/identity/*.blood "$$temp/src/"; \
	for mode in proof changed shared_inputs; do \
		cp src/identity.blood src/pairs.blood "$$temp/src/"; \
		case "$$mode" in \
			proof) sed 's/if l.kind == leaner.DECL_DEF ||/if l.kind == leaner.DECL_THM || l.kind == leaner.DECL_DEF ||/' src/identity.blood >"$$temp/src/identity.blood";; \
			changed) sed 's/    enqueue(mut c.terms, l.type_expr, r.type_expr)/    if l.kind != leaner.DECL_THM { enqueue(mut c.terms, l.type_expr, r.type_expr) }/' src/identity.blood >"$$temp/src/identity.blood";; \
			shared_inputs) sed 's/if paths\[i\] == path/if i == paths.len() \&\& paths[i] == path/' src/pairs.blood >"$$temp/src/pairs.blood";; \
		esac; \
		(cd "$$temp"; "$$root/$(BLOOD)" build blood_lean.identity.main --release --opt 1 --offline -o mutated) >&2; \
		dir=$$(mktemp -d "$$temp/work.XXXXXXXX"); rc=0; "$$temp/mutated" "$$dir" >"$$temp/out" 2>"$$temp/err" || rc=$$?; \
		test "$$rc" = 1; grep -Fxq "$$mode" "$$temp/err"; \
	done; \
	$(MAKE) -s -f bench/identity/Makefile identity | cmp - bench/identity.json; \
	printf '%s\n' '{"mutations":3,"detected":3,"clean":true}'
