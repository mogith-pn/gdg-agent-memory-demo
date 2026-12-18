#!/usr/bin/env bash
# One-time setup, run from your laptop as the project owner.
# Creates what must exist BEFORE Pulumi/CI can run:
#   - Pulumi state bucket (shared by laptop and CI)
#   - Artifact Registry repo for the Hindsight image
#   - CI service account + Workload Identity Federation for GitHub (no JSON keys)
#   - optional budget alert
# Safe to re-run. `bootstrap.sh teardown` removes all of it (run after `make down`).
set -euo pipefail

cd "$(dirname "$0")/.."
[[ -f .env ]] || { echo "Missing .env (copy .env.example)"; exit 1; }
# shellcheck disable=SC1091
set -a; source .env; set +a

: "${GCP_PROJECT_ID:?set in .env}"
: "${GCP_REGION:?set in .env}"
: "${GITHUB_REPO:?set in .env, e.g. your-user/gdg-demo-app}"

P="$GCP_PROJECT_ID"
BUCKET="gs://${P}-pulumi-state"
AR_REPO="gdg-demo"
SA_NAME="gh-deployer"
SA="${SA_NAME}@${P}.iam.gserviceaccount.com"
POOL="github"
PROVIDER="github-oidc"
NUM="$(gcloud projects describe "$P" --format='value(projectNumber)')"

if [[ "${1:-}" == "teardown" ]]; then
  read -r -p "Delete state bucket, image repo, CI identity in ${P}? Run 'make down' first. [y/N] " a
  [[ "$a" == "y" ]] || exit 0
  gcloud iam workload-identity-pools delete "$POOL" --location=global --project "$P" -q || true
  gcloud iam service-accounts delete "$SA" --project "$P" -q || true
  gcloud artifacts repositories delete "$AR_REPO" --location "$GCP_REGION" --project "$P" -q || true
  gcloud storage rm -r "$BUCKET" || true
  echo "Bootstrap resources deleted. To remove EVERYTHING incl. billing: gcloud projects delete $P"
  exit 0
fi

echo "==> 1/6 Enable bootstrap APIs"
gcloud services enable --project "$P" \
  iam.googleapis.com iamcredentials.googleapis.com sts.googleapis.com \
  artifactregistry.googleapis.com storage.googleapis.com \
  cloudresourcemanager.googleapis.com serviceusage.googleapis.com \
  billingbudgets.googleapis.com run.googleapis.com

echo "==> 2/6 Pulumi state bucket ${BUCKET}"
gcloud storage buckets describe "$BUCKET" >/dev/null 2>&1 || \
  gcloud storage buckets create "$BUCKET" --project "$P" --location "$GCP_REGION" --uniform-bucket-level-access
gcloud storage buckets update "$BUCKET" --versioning

echo "==> 3/6 Artifact Registry repo ${AR_REPO}"
gcloud artifacts repositories describe "$AR_REPO" --location "$GCP_REGION" --project "$P" >/dev/null 2>&1 || \
  gcloud artifacts repositories create "$AR_REPO" --repository-format docker \
    --location "$GCP_REGION" --project "$P" --description "GDG agent memory demo"

echo "==> 4/6 CI service account ${SA}"
gcloud iam service-accounts describe "$SA" --project "$P" >/dev/null 2>&1 || \
  gcloud iam service-accounts create "$SA_NAME" --project "$P" --display-name "GitHub Actions deployer"
# Enough to create/destroy the stack. projectIamAdmin is powerful; fine for a
# personal demo project, and only YOUR repo's workflows can use this identity.
for role in roles/alloydb.admin roles/run.admin roles/compute.networkAdmin \
  roles/servicenetworking.networksAdmin roles/secretmanager.admin \
  roles/iam.serviceAccountAdmin roles/iam.serviceAccountUser \
  roles/resourcemanager.projectIamAdmin roles/serviceusage.serviceUsageAdmin \
  roles/artifactregistry.writer; do
  gcloud projects add-iam-policy-binding "$P" --member "serviceAccount:${SA}" --role "$role" \
    --condition=None -q >/dev/null
done
gcloud storage buckets add-iam-policy-binding "$BUCKET" --member "serviceAccount:${SA}" \
  --role roles/storage.objectAdmin >/dev/null

echo "==> 5/6 Workload Identity Federation for ${GITHUB_REPO}"
gcloud iam workload-identity-pools describe "$POOL" --location global --project "$P" >/dev/null 2>&1 || \
  gcloud iam workload-identity-pools create "$POOL" --location global --project "$P" --display-name "GitHub"
gcloud iam workload-identity-pools providers describe "$PROVIDER" --workload-identity-pool "$POOL" \
  --location global --project "$P" >/dev/null 2>&1 || \
  gcloud iam workload-identity-pools providers create-oidc "$PROVIDER" --project "$P" \
    --location global --workload-identity-pool "$POOL" \
    --issuer-uri "https://token.actions.githubusercontent.com" \
    --attribute-mapping "google.subject=assertion.sub,attribute.repository=assertion.repository" \
    --attribute-condition "assertion.repository=='${GITHUB_REPO}'"
gcloud iam service-accounts add-iam-policy-binding "$SA" --project "$P" \
  --role roles/iam.workloadIdentityUser \
  --member "principalSet://iam.googleapis.com/projects/${NUM}/locations/global/workloadIdentityPools/${POOL}/attribute.repository/${GITHUB_REPO}" >/dev/null
# Lets CI mint an ID token for the smoke test against private Cloud Run.
gcloud iam service-accounts add-iam-policy-binding "$SA" --project "$P" \
  --role roles/iam.serviceAccountTokenCreator --member "serviceAccount:${SA}" >/dev/null

echo "==> 6/6 Budget alert"
if [[ -n "${BILLING_ACCOUNT_ID:-}" ]]; then
  if gcloud billing budgets list --billing-account "$BILLING_ACCOUNT_ID" --format='value(displayName)' | grep -qx "gdg-demo"; then
    echo "    budget exists"
  else
    # Currency MUST match your billing account currency (INR for most Indian accounts).
    gcloud billing budgets create --billing-account "$BILLING_ACCOUNT_ID" --display-name "gdg-demo" \
      --budget-amount "${BUDGET_AMOUNT:-1000}${BUDGET_CURRENCY:-INR}" --filter-projects "projects/${P}" \
      --threshold-rule percent=0.5 --threshold-rule percent=0.9 --threshold-rule percent=1.0
  fi
else
  echo "    skipped (BILLING_ACCOUNT_ID not set)"
fi

WIF="projects/${NUM}/locations/global/workloadIdentityPools/${POOL}/providers/${PROVIDER}"
cat <<EOF

Bootstrap done. Add these to GitHub (repo Settings > Secrets and variables > Actions),
or run the commands below (needs: gh auth login --hostname github.com):

  GH_HOST=github.com gh variable set GCP_PROJECT_ID --repo ${GITHUB_REPO} --body "${P}"
  GH_HOST=github.com gh variable set GCP_REGION     --repo ${GITHUB_REPO} --body "${GCP_REGION}"
  GH_HOST=github.com gh variable set WIF_PROVIDER   --repo ${GITHUB_REPO} --body "${WIF}"
  GH_HOST=github.com gh variable set DEPLOYER_SA    --repo ${GITHUB_REPO} --body "${SA}"
  GH_HOST=github.com gh secret   set PULUMI_CONFIG_PASSPHRASE --repo ${GITHUB_REPO}   # paste the same passphrase as in .env

Also put this in .env:  DEPLOYER_SA=${SA}
Next: make init
EOF
