output "cloud_run_service_name" {
  description = "Cloud Run service name."
  value       = google_cloud_run_v2_service.debezium_server.name
}

output "cloud_run_service_uri" {
  description = "Cloud Run service URI."
  value       = google_cloud_run_v2_service.debezium_server.uri
}

output "service_account_email" {
  description = "Service account used by the Cloud Run service."
  value       = google_service_account.debezium.email
}

output "pubsub_topic" {
  description = "Pub/Sub topic receiving Debezium CDC events."
  value       = google_pubsub_topic.cdc_events.name
}

output "pubsub_subscription" {
  description = "Pub/Sub subscription for Dataflow."
  value       = google_pubsub_subscription.cdc_events.name
}

output "deadletter_topic" {
  description = "Dead-letter topic for failed messages."
  value       = google_pubsub_topic.deadletter.name
}

output "dataflow_service_account_email" {
  description = "Service account used by the Dataflow pipeline."
  value       = google_service_account.dataflow.email
}

output "dataflow_staging_bucket" {
  description = "Cloud Storage bucket for Dataflow staging and temp files."
  value       = google_storage_bucket.dataflow_staging.name
}

output "bigquery_output_table" {
  description = "BigQuery output table for processed CDC events."
  value       = "${var.project_id}:${google_bigquery_dataset.cdc.dataset_id}.${google_bigquery_table.cdc_events.table_id}"
}
