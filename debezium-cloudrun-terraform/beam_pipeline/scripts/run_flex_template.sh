#!/usr/bin/env bash
set -euo pipefail

# Runs the Dataflow Flex Template as a streaming job.
# Run this script from the beam_pipeline directory:
#   cd beam_pipeline
#   ./scripts/run_flex_template.sh

PROJECT_ID="${PROJECT_ID:-your-gcp-project-id}"
REGION="${REGION:-australia-southeast1}"
DATAFLOW_BUCKET="${DATAFLOW_BUCKET:-gs://${PROJECT_ID}-dataflow-cdc-staging}"
TEMPLATE_PATH="${TEMPLATE_PATH:-${DATAFLOW_BUCKET}/templates/sqlserver-cdc-pipeline.json}"
JOB_NAME="${JOB_NAME:-sqlserver-cdc-pipeline-$(date +%Y%m%d-%H%M%S)}"
DATAFLOW_SERVICE_ACCOUNT="${DATAFLOW_SERVICE_ACCOUNT:-dataflow-cdc-sa@${PROJECT_ID}.iam.gserviceaccount.com}"

INPUT_SUBSCRIPTION="${INPUT_SUBSCRIPTION:-projects/${PROJECT_ID}/subscriptions/sqlserver-cdc-events-sub}"
OUTPUT_TABLE="${OUTPUT_TABLE:-${PROJECT_ID}:cdc_dataset.cdc_events}"
DEADLETTER_TOPIC="${DEADLETTER_TOPIC:-projects/${PROJECT_ID}/topics/sqlserver-cdc-deadletter}"

gcloud dataflow flex-template run "${JOB_NAME}" \
  --template-file-gcs-location "${TEMPLATE_PATH}" \
  --region "${REGION}" \
  --project "${PROJECT_ID}" \
  --service-account-email "${DATAFLOW_SERVICE_ACCOUNT}" \
  --parameters input_subscription="${INPUT_SUBSCRIPTION}" \
  --parameters output_table="${OUTPUT_TABLE}" \
  --parameters deadletter_topic="${DEADLETTER_TOPIC}"

echo "Dataflow job submitted: ${JOB_NAME}"
