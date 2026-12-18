# gdg-demo-app: Agent Memory Brain demo

Coding agents that remember. A coding agent (Cline / Copilot in VS Code) saves what
it learned after a verified fix (`retain`), and a fresh session looks it up (`recall`).

```
VS Code + Cline/Copilot ──MCP──► gcloud proxy (localhost:8080)
                                      │
                                      ▼
                    Hindsight on Cloud Run (private, CPU always on)
                         │                         │
                         ▼                         ▼
          AlloyDB free trial (pgvector)   Vertex AI: Gemini 2.5 Flash + embeddings
```

| Folder | What |
|---|---|
| `infra/` | Pulumi (Python): APIs, VPC, AlloyDB, secret, service account, Cloud Run |
| `hindsight-service/` | Hindsight image (official slim image), settings, smoke/reset scripts |
| `demo-app/` | Small app with planted bugs that the agent fixes on stage |
| `scripts/bootstrap.sh` | One-time: Pulumi state bucket, image repo, CI identity (no keys), budget |
| `.github/workflows/` | `ci` (lint + preview), `deploy` (build → up → smoke), `destroy` (manual) |

## Cost
Designed to fit the new-account free offers: AlloyDB **30-day free trial cluster**,
Cloud Run free tier (min instances 0 by default), Vertex AI paid from the $300 trial credits.
Expect roughly $0–5 of credits. A budget alert is created by bootstrap.

## Setup (once)
Needs: `gcloud`, `pulumi`, `docker` (with buildx), Python 3.9+, `make`. Mac/Linux (Windows: use WSL).

1. Create a GCP project with billing (free trial) and run `gcloud auth login`.
2. `cp .env.example .env` and fill it in.
3. `make bootstrap`, then set the printed GitHub variables/secret and put `DEPLOYER_SA` in `.env`.
4. `make init`, then commit `infra/Pulumi.dev.yaml`.
5. `make up` (first run ~15–20 min, AlloyDB is slow to create).
6. `make proxy` (keep it open), then `make smoke` in another terminal.

After that, **push to `main`** and CI builds, deploys and smoke-tests automatically.

## Daily commands
| Command | What |
|---|---|
| `make deploy` | Apply infra changes from your laptop |
| `make proxy` | Hindsight on `http://localhost:8080` |
| `make smoke` | Retain + recall check |
| `make reset` | Empty the demo memory bank |
| `make down-app` | Remove Cloud Run only, keep AlloyDB |
| `make down` | Destroy everything |
| `make nuke` | `down` + delete bootstrap resources |

## Talk day
- Run the `deploy` workflow manually with `min_instances = 1` about 30 min before (no cold start).
- `make reset`, then `git checkout -- demo-app/src` to bring the bugs back.
- After the talk: `make down` (or the `destroy` workflow with `all`).

## Watch out
- **AlloyDB free trial = one per project, ever.** Use `down-app` while iterating; `down` only at the end.
- The trial lasts 30 days, so create it ~2 weeks before the talk.
- Embedding size (768) is locked after the first memory. To change it, destroy and recreate the DB.
- New memories take ~20–45 s to become searchable.

git checkout -- demo-app/src demo-app/tests
Copy-Item demo-app\src\* ..\gdg-demo-control\src -Recurse -Force
Copy-Item demo-app\tests\* ..\gdg-demo-control\tests -Recurse -Force

