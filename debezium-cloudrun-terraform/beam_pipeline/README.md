# Apache Beam CDC Pipeline

This folder contains a starter Apache Beam Python pipeline for consuming Debezium CDC events from Pub/Sub and writing normalised records to BigQuery.

Flow:

```text
Pub/Sub subscription -> Apache Beam/Dataflow -> BigQuery
                              |
                              -> Pub/Sub dead-letter topic
```

## Files

- `pipeline.py` - Beam streaming pipeline code
- `requirements.txt` - Python dependencies
- `scripts/deploy_dataflow.sh` - deploys the pipeline to Cloud Dataflow
- `scripts/run_local_direct.sh` - runs the pipeline locally with DirectRunner
- `samples/sample_debezium_event.json` - sample Debezium event shape

## What the pipeline does

The starter pipeline:

1. Reads CDC events from a Pub/Sub subscription.
2. Parses Debezium JSON messages.
3. Extracts operation type, source metadata, before payload, and after payload.
4. Writes valid records to BigQuery.
5. Sends invalid records to a Pub/Sub dead-letter topic.

The BigQuery output is intentionally generic. For production, adjust the schema and transformation logic to match your downstream target model.

## Deploy to Dataflow

From this folder:

```bash
export PROJECT_ID="your-gcp-project-id"
export REGION="australia-southeast1"
export DATAFLOW_BUCKET="gs://${PROJECT_ID}-dataflow-cdc-staging"
export DATAFLOW_SERVICE_ACCOUNT="dataflow-cdc-sa@${PROJECT_ID}.iam.gserviceaccount.com"
export INPUT_SUBSCRIPTION="projects/${PROJECT_ID}/subscriptions/sqlserver-cdc-events-sub"
export OUTPUT_TABLE="${PROJECT_ID}:cdc_dataset.cdc_events"
export DEADLETTER_TOPIC="projects/${PROJECT_ID}/topics/sqlserver-cdc-deadletter"

./scripts/deploy_dataflow.sh
```

## Notes

- Pub/Sub provides at-least-once delivery, so the pipeline and downstream target should be designed for duplicate-safe processing.
- The sample `event_id` generation is generic. For production, use a stronger key based on SQL Server/Debezium metadata and source primary keys where available.
- Delete handling should be aligned with the target system. Some targets use soft deletes, while others use physical deletes or separate delete events.

## Deploying the pipeline to Dataflow

Terraform in this solution pack creates the supporting infrastructure: Pub/Sub topics and subscriptions, BigQuery tables, Cloud Storage staging bucket, service accounts, and IAM permissions. It does not start or manage the long-running Dataflow streaming job. The job is deployed using the scripts in `beam_pipeline/scripts`.

### Option 1: Submit directly with DataflowRunner

Use this option during development:

```bash
cd beam_pipeline
PROJECT_ID="your-gcp-project-id" ./scripts/deploy_dataflow.sh
```

### Option 2: Build and run a Dataflow Flex Template

Use this option for repeatable deployments:

```bash
cd beam_pipeline
PROJECT_ID="your-gcp-project-id" ./scripts/build_flex_template.sh
PROJECT_ID="your-gcp-project-id" ./scripts/run_flex_template.sh
```

The Flex Template flow is:

```text
Build pipeline container image → create template spec in Cloud Storage → run Dataflow job from template
```

Useful environment variables:

```bash
PROJECT_ID="your-gcp-project-id"
REGION="australia-southeast1"
REPOSITORY="cdc-containers"
DATAFLOW_BUCKET="gs://your-gcp-project-id-dataflow-cdc-staging"
INPUT_SUBSCRIPTION="projects/your-gcp-project-id/subscriptions/sqlserver-cdc-events-sub"
OUTPUT_TABLE="your-gcp-project-id:cdc_dataset.cdc_events"
DEADLETTER_TOPIC="projects/your-gcp-project-id/topics/sqlserver-cdc-deadletter"
DATAFLOW_SERVICE_ACCOUNT="dataflow-cdc-sa@your-gcp-project-id.iam.gserviceaccount.com"
```

To cancel a streaming job:

```bash
cd beam_pipeline
PROJECT_ID="your-gcp-project-id" REGION="australia-southeast1" JOB_ID="<dataflow-job-id>" ./scripts/cancel_dataflow_job.sh
```
