#!/usr/bin/env bash
set -euo pipefail

# Builds the Apache Beam Python pipeline as a Dataflow Flex Template.
# Run this script from the beam_pipeline directory:
#   cd beam_pipeline
#   ./scripts/build_flex_template.sh

PROJECT_ID="${PROJECT_ID:-your-gcp-project-id}"
REGION="${REGION:-australia-southeast1}"
REPOSITORY="${REPOSITORY:-cdc-containers}"
IMAGE_NAME="${IMAGE_NAME:-cdc-beam-pipeline}"
IMAGE_TAG="${IMAGE_TAG:-v1}"
DATAFLOW_BUCKET="${DATAFLOW_BUCKET:-gs://${PROJECT_ID}-dataflow-cdc-staging}"
TEMPLATE_PATH="${TEMPLATE_PATH:-${DATAFLOW_BUCKET}/templates/sqlserver-cdc-pipeline.json}"

IMAGE_URI="${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPOSITORY}/${IMAGE_NAME}:${IMAGE_TAG}"

gcloud config set project "${PROJECT_ID}"

gcloud services enable \
  artifactregistry.googleapis.com \
  cloudbuild.googleapis.com \
  dataflow.googleapis.com \
  storage.googleapis.com

# Create the Artifact Registry repository if it does not already exist.
if ! gcloud artifacts repositories describe "${REPOSITORY}" --location "${REGION}" >/dev/null 2>&1; then
  gcloud artifacts repositories create "${REPOSITORY}" \
    --repository-format=docker \
    --location="${REGION}" \
    --description="CDC pipeline container images"
fi

# Build and push the Flex Template container image.
gcloud builds submit \
  --tag "${IMAGE_URI}" \
  --file Dockerfile.flex \
  .

# Create the Flex Template spec file in Cloud Storage.
gcloud dataflow flex-template build "${TEMPLATE_PATH}" \
  --image "${IMAGE_URI}" \
  --sdk-language "PYTHON" \
  --metadata-file "metadata.json" \
  --project "${PROJECT_ID}"

echo "Flex Template built: ${TEMPLATE_PATH}"
echo "Image pushed: ${IMAGE_URI}"
