include bench/stride/Makefile

SP := .build/spines
SC := bench/spines
SPINE_FILES := $(STRIDE_INPUTS) $(SC)/Makefile $(SC)/ops.patch $(SC)/entry.blood $(SC)/report.blood $(SC)/counts.blood

$(SP)/count: $(SPINE_FILES)
	@set -eu; mkdir -p $(SP); root=$$PWD; tmp=$$(mktemp -d $(SP)/count.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	cp -R src vendor package.blood package.lock workspace.blood "$$tmp/"; \
	for p in $(PK)/lanes.patch $(DG)/cycle.patch $(SD)/work.patch $(SC)/ops.patch; do patch -s -f -F0 -d "$$tmp/vendor/leaner" -p1 < "$$p"; done; \
	cp $(SC)/counts.blood "$$tmp/vendor/leaner/src/"; \
	cp $(SC)/entry.blood $(SC)/report.blood "$$tmp/src/"; \
	(cd "$$tmp" && "$$root/$(BLOOD)" build blood_lean.spines.main --release --opt 1 --offline -o count) >&2; \
	mv "$$tmp/count" "$@"
.PHONY: spine-sample spine-proof spine-table spine-node spine-public spine-local verify-spines
export KEY
spine-sample: $(SP)/count
	@$(SP)/count sample "$${KEY:-Golden}"

spine-proof:
	@lean -DwarningAsError=true $(SC)/Buckets.lean

spine-table: $(SP)/count
	@$(SP)/count table

spine-node: $(SP)/count
	@$(SP)/count node "$${KEY:-root}"

spine-public: $(SP)/count $(GOLD) spine-proof
	@set -eu; for trial in 1 2; do $(SP)/count sample Golden | cmp - $(SC)/Golden.json; done

spine-local: $(SP)/count
	@set -eu; for key in Chain Budget; do for trial in 1 2; do \
	     $(SP)/count sample "$$key" | cmp - "$(SC)/$$key.json"; \
	done; done

verify-spines: $(SP)/count spine-proof
	@set -eu; tmp=$$(mktemp -d $(SP)/audit.XXXXXXXX); trap 'rm -r "$$tmp"' EXIT; \
	$(SP)/count table > "$$tmp/table"; cmp "$$tmp/table" $(SC)/metrics.tsv; \
	for key in root fields table; do $(SP)/count node "$$key" | jq -e 'type=="object"' >/dev/null; done; \
	for key in Golden Chain Budget; do \
	  $(SP)/count node "$$key" > "$$tmp/node"; \
	  awk -v key="$$key" 'NR==1 || $$1==key' "$$tmp/table" | cmp - "$$tmp/node"; \
	done; \
	for mutation in '.export_sha256="bad"' '.ranges[0].fallback=1' '.ranges[0].expected_args+=1' \
	    '.ranges[1].reads=[]' '.ranges[0].infer_heads[1]=1' '.ranges[0].infer_arity[0]=0' \
	    '.ranges[0].dependent[1]=1' '.ranges[0].reads=[.ranges[0].reads[]|0]' \
	    '.ranges[1].eval_misses=999999999' '.ranges[1].infer_reads[4]=90000'; do \
	    jq -c "$$mutation" $(SC)/Golden.json > "$$tmp/bad"; \
	    rc=0; $(SP)/count check Golden "$$tmp/bad" > "$$tmp/out" 2> "$$tmp/err" || rc=$$?; \
	    test "$$rc" = 1; test ! -s "$$tmp/out"; grep -Eq '^spine_' "$$tmp/err"; \
	done; \
	(cd $(SC) && shasum -a 256 -c -s sha256)
