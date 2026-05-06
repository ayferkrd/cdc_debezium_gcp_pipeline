#!/usr/bin/env bash

PROJECT_ID="your-gcp-project-id"
REGION="australia-southeast1"
REPOSITORY="cdc-containers"
IMAGE_NAME="debezium-server"
IMAGE_TAG="v1"

gcloud config set project "$PROJECT_ID"
gcloud services enable \
  run.googleapis.com \
  artifactregistry.googleapis.com \
  cloudbuild.googleapis.com \
  pubsub.googleapis.com \
  secretmanager.googleapis.com

  gcloud artifacts repositories create "$REPOSITORY" \
  --repository-format=docker \
  --location="$REGION" \
  --description="Container images for CDC services"

  IMAGE_URI="${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPOSITORY}/${IMAGE_NAME}:${IMAGE_TAG}"

gcloud builds submit \
  --tag "$IMAGE_URI"

  gcloud iam service-accounts create debezium-server-sa \
  --display-name="Debezium Server Cloud Run service account"

  gcloud projects add-iam-policy-binding "$PROJECT_ID" \
  --member="serviceAccount:debezium-server-sa@${PROJECT_ID}.iam.gserviceaccount.com" \
  --role="roles/pubsub.publisher"

  gcloud projects add-iam-policy-binding "$PROJECT_ID" \
  --member="serviceAccount:debezium-server-sa@${PROJECT_ID}.iam.gserviceaccount.com" \
  --role="roles/secretmanager.secretAccessor"

  ##store secrets in secret mng

  printf "sqlserver-password-value" | gcloud secrets create sqlserver-password \
  --data-file=-

printf "offset-db-password-value" | gcloud secrets create offset-db-password \
  --data-file=-


  ##Deploy Debezium Server to Cloud Run

  SERVICE_NAME="debezium-server"

gcloud run deploy "$SERVICE_NAME" \
  --image "$IMAGE_URI" \
  --region "$REGION" \
  --platform managed \
  --service-account "debezium-server-sa@${PROJECT_ID}.iam.gserviceaccount.com" \
  --no-allow-unauthenticated \
  --min-instances 1 \
  --max-instances 1 \
  --no-cpu-throttling \
  --memory 1Gi \
  --cpu 1 \
  --set-env-vars "GCP_PROJECT_ID=${PROJECT_ID},SQLSERVER_HOST=<sql-server-host>,SQLSERVER_USER=<sql-user>,SQLSERVER_DATABASE=<database>,OFFSET_DB_URL=jdbc:sqlserver://<host>:1433;databaseName=<state-db>;encrypt=false;trustServerCertificate=true,OFFSET_DB_USER=<offset-user>" \
  --set-secrets "SQLSERVER_PASSWORD=sqlserver-password:latest,OFFSET_DB_PASSWORD=offset-db-password:latest"





 ## If SQL Server is reachable only through a private network, add a Serverless VPC Access connector:

gcloud run deploy "$SERVICE_NAME" \
  --image "$IMAGE_URI" \
  --region "$REGION" \
  --vpc-connector "<vpc-connector-name>" \
  --egress-settings private-ranges-only \
  --min-instances 1 \
  --max-instances 1 \
  --no-cpu-throttling