# Agent memory demo. Run `make help`.
SHELL := /bin/bash
-include .env
export

STACK     ?= dev
REGISTRY  := $(GCP_REGION)-docker.pkg.dev/$(GCP_PROJECT_ID)/gdg-demo
IMAGE_TAG ?= $(shell git rev-parse --short HEAD 2>/dev/null || echo dev)
BANK      ?= gdg-demo
PULUMI    := cd infra && pulumi

.PHONY: help bootstrap login init deps image preview deploy up down-app down nuke proxy smoke reset lint

help: ## Show commands
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-10s %s\n", $$1, $$2}'

bootstrap: ## One-time: state bucket, image repo, CI identity, budget
	./scripts/bootstrap.sh

login:
	@cd infra && pulumi login gs://$(GCP_PROJECT_ID)-pulumi-state >/dev/null

init: login ## One-time: create the Pulumi stack + config (then commit infra/Pulumi.dev.yaml)
	$(PULUMI) stack select --create $(STACK)
	$(PULUMI) config set gcp:project $(GCP_PROJECT_ID)
	$(PULUMI) config set gcp:region $(GCP_REGION)
	$(PULUMI) config set deployerSa "$(DEPLOYER_SA)"

deps:
	$(PULUMI) install

image: ## Build + push the Hindsight image (linux/amd64, works on Apple Silicon)
	gcloud auth configure-docker $(GCP_REGION)-docker.pkg.dev -q
	docker buildx build --platform linux/amd64 \
	  -t $(REGISTRY)/hindsight:$(IMAGE_TAG) -t $(REGISTRY)/hindsight:latest \
	  --push hindsight-service

preview: login deps ## Show what would change
	$(PULUMI) preview --stack $(STACK) --diff

deploy: login deps ## Apply infra + Cloud Run with IMAGE_TAG
	$(PULUMI) up --stack $(STACK) --yes

up: image deploy ## Build image and deploy everything (first run ~15-20 min)

down-app: login deps ## Remove Cloud Run only, KEEP AlloyDB (use while iterating)
	DEPLOY_APP=false $(PULUMI) up --stack $(STACK) --yes

down: login deps ## Destroy the whole stack (AlloyDB free trial cannot be re-created in this project!)
	@read -p "Destroy EVERYTHING incl. AlloyDB? Type 'destroy': " a; [[ "$$a" == "destroy" ]]
	$(PULUMI) destroy --stack $(STACK) --yes

nuke: down ## down + delete bootstrap resources (bucket, image repo, CI identity)
	./scripts/bootstrap.sh teardown

proxy: ## Open private Hindsight on http://localhost:8080 (keep this running)
	gcloud run services proxy hindsight --region $(GCP_REGION) --project $(GCP_PROJECT_ID) --port 8080

smoke: ## Retain + recall test through the proxy
	BASE_URL=http://localhost:8080 ./hindsight-service/scripts/smoke.sh

reset: ## Empty the demo memory bank (before rehearsal / talk)
	BASE_URL=http://localhost:8080 BANK=$(BANK) ./hindsight-service/scripts/reset-bank.sh

lint: ## Lint Python + shell
	ruff check .
	shellcheck scripts/*.sh hindsight-service/scripts/*.sh
