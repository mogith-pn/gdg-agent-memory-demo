# Agent memory demo. Run `make help`.
SHELL := /bin/bash
-include .env
export

STACK     ?= dev
REGISTRY  := $(GCP_REGION)-docker.pkg.dev/$(GCP_PROJECT_ID)/gdg-demo
IMAGE_TAG ?= $(shell git rev-parse --short HEAD 2>/dev/null || echo dev)
BANK      ?= gdg-demo
PULUMI    := cd infra && pulumi
LOCAL_LLM ?= vertex
export GCP_PROJECT := $(GCP_PROJECT_ID)
COMPOSE   := docker compose -f local/docker-compose.yml $(if $(filter gemini,$(LOCAL_LLM)),-f local/docker-compose.gemini.yml)

.PHONY: help bootstrap login init deps image preview deploy up down-app down nuke proxy smoke reset lint \
        local-up local-down local-wipe local-logs recall \
        db-public-on db-public-off db-proxy db-shell preload check control-copy

ALLOYDB_INSTANCE := projects/$(GCP_PROJECT_ID)/locations/$(GCP_REGION)/clusters/gdg-memory/instances/gdg-memory-primary
APP ?= demo-app

help: ## Show commands
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-11s %s\n", $$1, $$2}'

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

# ---------- Local development: same image + settings, Postgres instead of AlloyDB ----------
local-up: ## Run Hindsight + Postgres on http://localhost:8080 (LOCAL_LLM=vertex|gemini)
	$(COMPOSE) up -d --build
	@echo "Waiting for Hindsight (first start runs DB migrations)..."
	@for i in $$(seq 1 60); do curl -sf http://localhost:8080/health >/dev/null && { echo "Ready: http://localhost:8080"; exit 0; }; sleep 2; done; \
	  echo "Not healthy after 2 min. Run: make local-logs"; exit 1

local-down: ## Stop the local stack (memories are kept)
	$(COMPOSE) down

local-wipe: ## Stop the local stack AND delete local memories
	$(COMPOSE) down --volumes

local-logs: ## Follow local Hindsight logs
	$(COMPOSE) logs -f hindsight

recall: ## Ask memory a question: make recall Q="how do I convert to IST?"
	@Q="$(Q)" python3 -c 'import json,os; print(json.dumps({"query": os.environ["Q"]}))' \
	  | curl -sS -X POST http://localhost:8080/v1/default/banks/$(BANK)/memories/recall -H 'Content-Type: application/json' -d @- \
	  | python3 -c 'import json,sys; r=json.load(sys.stdin).get("results",[]); print(f"{len(r)} memories"); [print("-", x.get("text", x)) for x in r]'

# ---------- Development scenarios (see TESTING.md) ----------
db-public-on: login deps ## Allow laptop -> AlloyDB via Auth Proxy (adds a public IP, IAM-only)
	cd infra && pulumi config set alloydbPublicIp true && pulumi up --stack $(STACK) --yes

db-public-off: login deps ## Remove the AlloyDB public IP again
	cd infra && pulumi config set alloydbPublicIp false && pulumi up --stack $(STACK) --yes

db-proxy: ## Open AlloyDB on localhost:5433 (needs alloydb-auth-proxy + db-public-on; keep running)
	alloydb-auth-proxy "$(ALLOYDB_INSTANCE)" --public-ip --port 5433

db-shell: ## psql into AlloyDB through db-proxy (password read from Secret Manager)
	@PGPASSWORD="$$(gcloud secrets versions access latest --secret hindsight-db-url --project $(GCP_PROJECT_ID) \
	  | python3 -c 'import sys,urllib.parse as u; print(u.urlparse(sys.stdin.read().strip()).password)')" \
	  psql "host=127.0.0.1 port=5433 user=postgres dbname=postgres sslmode=disable"

preload: ## Load team-knowledge memories into the demo bank (via proxy or local-up)
	BASE_URL=http://localhost:8080 BANK=$(BANK) python3 scenarios/preload/preload.py

check: ## Score an app copy on hidden checks: make check APP=demo-app | APP=../gdg-demo-control
	@echo "== Hidden acceptance checks for $(APP)"
	-PYTHONPATH=$(APP)/src python3 -m pytest -q -p no:cacheprovider scenarios/checks
	@echo "== App's own tests"
	-cd $(APP) && python3 -m pytest -q -p no:cacheprovider

control-copy: ## Create ../gdg-demo-control: same app, NO memory skill/rules/MCP
	./scenarios/make-control-copy.sh
