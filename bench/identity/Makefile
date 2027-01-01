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
