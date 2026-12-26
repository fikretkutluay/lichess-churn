#!/usr/bin/env bash
# One-time GCP setup: image registry, service accounts and keyless GitHub access.
# Safe to run again: existing resources are left in place.
set -euo pipefail
cd "$(dirname "$0")"

PROJECT="${PROJECT:-lichess-churn-2026}"
REGION="${REGION:-us-central1}"
# Numeric GitHub repository ID. Unlike the name, it cannot be reused by someone else.
GITHUB_REPO_ID="${GITHUB_REPO_ID:-1513131856}"

REGISTRY="lichess-churn"
POOL="github"
PROVIDER="github-main"
INGEST_SA="ingest-sa@${PROJECT}.iam.gserviceaccount.com"
DEPLOYER_SA="deployer-sa@${PROJECT}.iam.gserviceaccount.com"

# New service accounts take a few seconds to become visible to IAM.
retry() {
  for _ in 1 2 3 4 5; do
    "$@" >/dev/null && return 0
    sleep 5
  done
  "$@" >/dev/null
}

echo "Artifact Registry"
gcloud artifacts repositories describe "$REGISTRY" --location "$REGION" --project "$PROJECT" >/dev/null 2>&1 ||
  gcloud artifacts repositories create "$REGISTRY" --repository-format docker \
    --location "$REGION" --project "$PROJECT" --quiet
gcloud artifacts repositories set-cleanup-policies "$REGISTRY" --location "$REGION" \
  --project "$PROJECT" --policy artifact-cleanup-policy.json --no-dry-run --quiet >/dev/null

echo "Service accounts"
for account in "ingest-sa:Runs the ingestion job" "deployer-sa:Deploys from GitHub Actions"; do
  name="${account%%:*}"
  gcloud iam service-accounts describe "${name}@${PROJECT}.iam.gserviceaccount.com" \
    --project "$PROJECT" >/dev/null 2>&1 ||
    gcloud iam service-accounts create "$name" --display-name "${account#*:}" --project "$PROJECT" --quiet
done

echo "Deployer permissions"
retry gcloud artifacts repositories add-iam-policy-binding "$REGISTRY" --location "$REGION" \
  --project "$PROJECT" --member "serviceAccount:${DEPLOYER_SA}" --role roles/artifactregistry.writer --quiet
retry gcloud projects add-iam-policy-binding "$PROJECT" \
  --member "serviceAccount:${DEPLOYER_SA}" --role roles/run.developer --condition None --quiet
retry gcloud iam service-accounts add-iam-policy-binding "$INGEST_SA" --project "$PROJECT" \
  --member "serviceAccount:${DEPLOYER_SA}" --role roles/iam.serviceAccountUser --quiet

echo "Keyless access for GitHub Actions, main branch only"
gcloud iam workload-identity-pools describe "$POOL" --location global --project "$PROJECT" >/dev/null 2>&1 ||
  gcloud iam workload-identity-pools create "$POOL" --location global --project "$PROJECT" --quiet
gcloud iam workload-identity-pools providers describe "$PROVIDER" --workload-identity-pool "$POOL" \
  --location global --project "$PROJECT" >/dev/null 2>&1 ||
  gcloud iam workload-identity-pools providers create-oidc "$PROVIDER" \
    --workload-identity-pool "$POOL" --location global --project "$PROJECT" --quiet \
    --issuer-uri "https://token.actions.githubusercontent.com" \
    --attribute-mapping "google.subject=assertion.sub,attribute.repository_id=assertion.repository_id" \
    --attribute-condition "assertion.repository_id == '${GITHUB_REPO_ID}' && assertion.ref == 'refs/heads/main'"

PROJECT_NUMBER="$(gcloud projects describe "$PROJECT" --format 'value(projectNumber)')"
retry gcloud iam service-accounts add-iam-policy-binding "$DEPLOYER_SA" --project "$PROJECT" \
  --role roles/iam.workloadIdentityUser --quiet \
  --member "principalSet://iam.googleapis.com/projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/${POOL}/attribute.repository_id/${GITHUB_REPO_ID}"

echo "Done. Provider:"
echo "projects/${PROJECT_NUMBER}/locations/global/workloadIdentityPools/${POOL}/providers/${PROVIDER}"
