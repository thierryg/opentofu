.DEFAULT_GOAL := help
PY       ?= python3
MD2PDF   := $(PY) tools/md2pdf.py
IMAGE    := opentofu-course-pdf:local
MODULES  ?=

.PHONY: help pdf handbook slides talk docs-check pdf-docker lab-check lab-reset lab-up lab-down test test-policies provider clean

help: ## List targets
	@grep -hE '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | sed 's/:.*## /\t/' | expand -t 16

pdf: handbook slides talk ## Build the three PDFs with local tools
handbook: ## A4 handbook
	$(MD2PDF) --format handbook --output build/opentofu-handbook.pdf
slides: ## 16:9 slides, optionally MODULES=07,16
	$(MD2PDF) --format slides $(if $(MODULES),--modules $(MODULES)) --output build/opentofu-slides.pdf
talk: ## Two-hour talk
	$(MD2PDF) --format slides --talk --output build/opentofu-talk.pdf
docs-check: ## Links, IDs, schedule totals, HCL snippets
	$(PY) tools/check_docs.py
pdf-docker: ## Build the PDFs in a container, no local dependency
	docker build -q -t $(IMAGE) -f tools/Dockerfile tools
	tools/docker-build.sh $(IMAGE)

lab-check: ## Check the workstation
	labs/platform/lab-check.sh
lab-reset: ## Recreate work/lab-NN: make lab-reset LAB=07
	labs/platform/lab-reset.sh $(LAB)
lab-up: ## Start the long-running services
	docker compose -f labs/platform/compose.yaml up -d --build --wait
lab-down: ## Stop them and delete their data
	docker compose -f labs/platform/compose.yaml down -v
provider: ## Build the hil provider into provider-hil/dist
	$(MAKE) -C provider-hil build
test: ## Run every lab verification, or LABS="lab-07 lab-16"
	labs/platform/run-all.sh $(LABS)
test-policies: ## Rego unit tests
	opa check --strict policies && opa test policies

clean: ## Remove generated files, keep the PDFs
	rm -rf build/cache work provider-hil/dist tools/__pycache__
