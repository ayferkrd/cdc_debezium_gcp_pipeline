#!/usr/bin/env bash
set -euo pipefail

# Deploy the Apache Beam CDC pipeline to Google Cloud Dataflow.
# Update the variables below or export them before running this script.

PROJECT_ID="${PROJECT_ID:-your-gcp-project-id}"
REGION="${REGION:-australia-southeast1}"
JOB_NAME="${JOB_NAME:-sqlserver-cdc-to-bigquery}"
INPUT_SUBSCRIPTION="${INPUT_SUBSCRIPTION:-projects/${PROJECT_ID}/subscriptions/sqlserver-cdc-events-sub}"
OUTPUT_TABLE="${OUTPUT_TABLE:-${PROJECT_ID}:cdc_dataset.cdc_events}"
DEADLETTER_TOPIC="${DEADLETTER_TOPIC:-projects/${PROJECT_ID}/topics/sqlserver-cdc-deadletter}"
DATAFLOW_BUCKET="${DATAFLOW_BUCKET:-gs://${PROJECT_ID}-dataflow-cdc-staging}"
DATAFLOW_SERVICE_ACCOUNT="${DATAFLOW_SERVICE_ACCOUNT:-dataflow-cdc-sa@${PROJECT_ID}.iam.gserviceaccount.com}"

python3 -m pip install --upgrade pip
python3 -m pip install -r requirements.txt

python3 pipeline.py \
  --runner DataflowRunner \
  --project "${PROJECT_ID}" \
  --region "${REGION}" \
  --job_name "${JOB_NAME}" \
  --temp_location "${DATAFLOW_BUCKET}/temp" \
  --staging_location "${DATAFLOW_BUCKET}/staging" \
  --input_subscription "${INPUT_SUBSCRIPTION}" \
  --output_table "${OUTPUT_TABLE}" \
  --deadletter_topic "${DEADLETTER_TOPIC}" \
  --service_account_email "${DATAFLOW_SERVICE_ACCOUNT}" \
  --streaming \
  --save_main_session \
  --requirements_file requirements.txt
