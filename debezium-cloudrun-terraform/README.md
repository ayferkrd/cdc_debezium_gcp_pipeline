# Debezium CDC on Google Cloud - Solution Pack

This solution pack contains example infrastructure and pipeline code for a lightweight CDC architecture:

```text
SQL Server -> Debezium Server on Cloud Run -> Pub/Sub -> Dataflow -> BigQuery/downstream targets
```

## Contents

```text
.
├── versions.tf
├── providers.tf
├── variables.tf
├── main.tf
├── outputs.tf
├── terraform.tfvars.example
├── README.md
└── beam_pipeline/
    ├── pipeline.py
    ├── requirements.txt
    ├── README.md
    ├── scripts/
    │   ├── deploy_dataflow.sh
    │   └── run_local_direct.sh
    └── samples/
        └── sample_debezium_event.json
```

## What Terraform creates

- Required Google Cloud APIs
- Cloud Run service for Debezium Server
- Dedicated Cloud Run service account
- Pub/Sub topic for CDC events
- Pub/Sub subscription for the Dataflow pipeline
- Pub/Sub dead-letter topic
- Optional Secret Manager secret containers
- Dataflow service account
- Dataflow staging Cloud Storage bucket
- BigQuery dataset and generic CDC events table
- IAM roles needed by the Cloud Run and Dataflow service accounts

Secret values are not stored in Terraform in this example. Add secret versions separately.

## Before applying Terraform

1. Build and push the Debezium Server container image.
2. Copy `terraform.tfvars.example` to `terraform.tfvars`.
3. Update all placeholder values.
4. Run Terraform.
5. Add Secret Manager secret versions if the secret containers were newly created.

Example secret version commands:

```bash
printf "your-sqlserver-password" | gcloud secrets versions add sqlserver-password --data-file=-
printf "your-offset-db-password" | gcloud secrets versions add offset-db-password --data-file=-
```

If the secret containers do not exist yet, run `terraform apply` first with `create_secrets = true`, then add the secret versions, then redeploy/apply again if needed.

## Deploy infrastructure

```bash
terraform init
terraform plan
terraform apply
```

## Deploy the Dataflow pipeline

After Terraform creates the Pub/Sub subscription, dead-letter topic, BigQuery table, and Dataflow service account:

```bash
cd beam_pipeline

export PROJECT_ID="your-gcp-project-id"
export REGION="australia-southeast1"
export DATAFLOW_BUCKET="gs://${PROJECT_ID}-dataflow-cdc-staging"
export DATAFLOW_SERVICE_ACCOUNT="dataflow-cdc-sa@${PROJECT_ID}.iam.gserviceaccount.com"
export INPUT_SUBSCRIPTION="projects/${PROJECT_ID}/subscriptions/sqlserver-cdc-events-sub"
export OUTPUT_TABLE="${PROJECT_ID}:cdc_dataset.cdc_events"
export DEADLETTER_TOPIC="projects/${PROJECT_ID}/topics/sqlserver-cdc-deadletter"

./scripts/deploy_dataflow.sh
```

The deploy script uses the Apache Beam `DataflowRunner` and deploys a streaming job.

## Important Cloud Run settings

The Cloud Run configuration uses:

- `min_instance_count = 1`, so the CDC service does not scale to zero.
- `max_instance_count = 1`, so only one Debezium Server instance runs for this connector configuration.
- `cpu_idle = false`, so CPU remains allocated for the continuous CDC process.

## Important Dataflow notes

- Pub/Sub uses at-least-once delivery, so the Beam pipeline and downstream target should be duplicate-safe.
- The provided Beam pipeline writes a generic CDC event table to BigQuery. Adjust the schema and transformation logic for your target model.
- The Dataflow service account may need additional roles depending on the chosen downstream target.
- The user or CI/CD identity deploying the Dataflow job needs permission to act as the Dataflow service account.

## Debezium notes

- Debezium Server 3.x includes JDBC storage support, so the Debezium JDBC storage JAR does not need to be copied manually.
- Check whether the SQL Server JDBC driver is already present in your Debezium Server image. If not, add `mssql-jdbc` to the image.
- Store Debezium offsets and schema history in durable external storage, not in the Cloud Run container filesystem.
- If SQL Server is reachable only through a private network, configure `vpc_connector_name`.

## Dataflow job deployment

Terraform creates the Dataflow prerequisites, but it does not start the Apache Beam streaming job. Use the shell scripts under `beam_pipeline/scripts` to deploy and run the pipeline.

Development deployment:

```bash
cd beam_pipeline
PROJECT_ID="your-gcp-project-id" ./scripts/deploy_dataflow.sh
```

Production-style Flex Template deployment:

```bash
cd beam_pipeline
PROJECT_ID="your-gcp-project-id" ./scripts/build_flex_template.sh
PROJECT_ID="your-gcp-project-id" ./scripts/run_flex_template.sh
```
