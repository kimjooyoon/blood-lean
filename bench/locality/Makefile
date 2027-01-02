include bench/stream/Makefile
.DEFAULT_GOAL := locality-report
LOC := bench/locality
LOUT := .build/locality
LBASE := $(ST_DEPS) $(LOC)/build.sh $(LOC)/common.blood
export ID

$(LOUT)/meter: $(LBASE) $(LOC)/count.patch $(LOC)/mcp.patch $(LOC)/session.blood $(LOC)/locality.blood $(LOC)/partition.blood $(LOC)/cli.blood $(LOC)/main.blood
	@sh $(LOC)/build.sh meter >&2

$(LOUT)/race: $(LBASE) $(LOC)/timing.patch $(LOC)/run.blood $(LOC)/ranges.blood $(LOC)/run_main.blood
	@sh $(LOC)/build.sh race >&2

.PHONY: locality-report locality-node locality-row locality-proof locality-run locality-public locality-check locality-check-public verify-locality

locality-report:
	@sh $(LOC)/report.sh "$${KEY:-wtn}" "$${FILE:-$(LOC)/samples.json}"

locality-node:
	@case "$${KEY:-root}" in root) jq -ce '.nodes.root' $(LOC)/graph.json ;; \
	pooled) sh $(LOC)/pool.sh "$${FILE:-$(LOC)/repeat.json}" ;; \
	graph/*) jq -ce --arg key "$${KEY#graph/}" '.nodes[$$key]' $(LOC)/graph.json ;; \
	peak/*) jq -ce --arg k "$${KEY#peak/}" '.[] | select(.module==$$k) | .result' $(LOC)/context.json ;; \
	plan/*) jq -ce --arg k "$${KEY#plan/}" '.[] | select(.module==$$k) | .plan | del(.row,.gains,.losses)' $(LOC)/plans.json ;; \
	changes/*) jq -ce --arg k "$${KEY#changes/}" '.[] | select(.module==$$k) | .plan | {gains,losses} | map_values(map([.id,.current.reads,.balanced.reads]))' $(LOC)/plans.json ;; \
	*) sh $(LOC)/report.sh "$$KEY" "$${FILE:-$(LOC)/samples.json}" ;; esac

locality-row: $(LOUT)/meter
	@$(LOUT)/meter "$${KEY:-golden}" "$${ID:-peak}"

locality-proof:
	@lean -DwarningAsError=true $(LOC)/Partition.lean

locality-run locality-public: $(LOUT)/meter $(LOUT)/race $(GOLD) $(SURFACE) $(STEPS)
	@set -eu; tmp=$$(mktemp $(LOUT)/measured.XXXXXXXX); trap 'rm -f "$$tmp"' EXIT; \
	sh $(LOC)/capture.sh $(if $(filter locality-public,$@),public,all) run > "$$tmp"; \
	sh $(LOC)/report.sh total "$$tmp" "$(LOC)/plans.json" $(if $(filter locality-public,$@),false,true) >/dev/null; cat "$$tmp"

locality-check locality-check-public: $(LOUT)/meter $(GOLD) $(SURFACE) $(STEPS)
	@sh $(LOC)/capture.sh $(if $(filter locality-check-public,$@),public,all) check

verify-locality: locality-proof locality-check-public $(LOUT)/race
	@sh $(LOC)/verify.sh
