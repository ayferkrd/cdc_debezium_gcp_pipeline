#!/usr/bin/env bash
set -euo pipefail

# Cancels a running Dataflow streaming job.
# Usage:
#   JOB_ID=<dataflow-job-id> ./scripts/cancel_dataflow_job.sh

PROJECT_ID="${PROJECT_ID:-your-gcp-project-id}"
REGION="${REGION:-australia-southeast1}"
JOB_ID="${JOB_ID:?Set JOB_ID to the Dataflow job ID to cancel}"

gcloud dataflow jobs cancel "${JOB_ID}" \
  --project "${PROJECT_ID}" \
  --region "${REGION}"
