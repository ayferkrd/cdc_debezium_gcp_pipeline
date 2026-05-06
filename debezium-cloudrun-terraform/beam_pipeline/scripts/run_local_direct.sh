#!/usr/bin/env bash
set -euo pipefail

# Local DirectRunner example. This still reads from Pub/Sub and writes to BigQuery,
# so your local environment must be authenticated with Google Cloud.

PROJECT_ID="${PROJECT_ID:-your-gcp-project-id}"
INPUT_SUBSCRIPTION="${INPUT_SUBSCRIPTION:-projects/${PROJECT_ID}/subscriptions/sqlserver-cdc-events-sub}"
OUTPUT_TABLE="${OUTPUT_TABLE:-${PROJECT_ID}:cdc_dataset.cdc_events}"
DEADLETTER_TOPIC="${DEADLETTER_TOPIC:-projects/${PROJECT_ID}/topics/sqlserver-cdc-deadletter}"

python3 -m pip install --upgrade pip
python3 -m pip install -r requirements.txt

python3 pipeline.py \
  --runner DirectRunner \
  --project "${PROJECT_ID}" \
  --input_subscription "${INPUT_SUBSCRIPTION}" \
  --output_table "${OUTPUT_TABLE}" \
  --deadletter_topic "${DEADLETTER_TOPIC}" \
  --streaming \
  --save_main_session
