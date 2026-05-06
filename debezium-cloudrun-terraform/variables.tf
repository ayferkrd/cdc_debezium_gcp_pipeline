variable "project_id" {
  description = "Google Cloud project ID."
  type        = string
}

variable "region" {
  description = "Google Cloud region for Cloud Run and Artifact Registry."
  type        = string
  default     = "australia-southeast1"
}

variable "service_name" {
  description = "Cloud Run service name for Debezium Server."
  type        = string
  default     = "debezium-server"
}

variable "image_uri" {
  description = "Full container image URI for Debezium Server, for example australia-southeast1-docker.pkg.dev/project/repo/debezium-server:v1."
  type        = string
}

variable "pubsub_topic_name" {
  description = "Pub/Sub topic where Debezium Server publishes CDC events."
  type        = string
  default     = "sqlserver-cdc-events"
}

variable "pubsub_subscription_name" {
  description = "Pub/Sub subscription consumed by the Dataflow pipeline."
  type        = string
  default     = "sqlserver-cdc-events-sub"
}

variable "deadletter_topic_name" {
  description = "Optional dead-letter topic for failed processing."
  type        = string
  default     = "sqlserver-cdc-deadletter"
}

variable "sqlserver_host" {
  description = "SQL Server host or private IP address."
  type        = string
}

variable "sqlserver_port" {
  description = "SQL Server port."
  type        = number
  default     = 1433
}

variable "sqlserver_user" {
  description = "SQL Server username used by Debezium."
  type        = string
}

variable "sqlserver_database" {
  description = "SQL Server database name to capture."
  type        = string
}

variable "sqlserver_table_include_list" {
  description = "Comma-separated list of tables to include, for example dbo.Customer,dbo.Order."
  type        = string
}

variable "debezium_topic_prefix" {
  description = "Debezium topic prefix for SQL Server connector events."
  type        = string
  default     = "sqlserver"
}

variable "offset_db_url" {
  description = "JDBC URL for durable Debezium offset/schema-history storage."
  type        = string
}

variable "offset_db_user" {
  description = "Username for durable Debezium offset/schema-history storage database."
  type        = string
}

variable "sqlserver_password_secret_id" {
  description = "Secret Manager secret ID containing the SQL Server password. Create the secret version outside this module or import it."
  type        = string
  default     = "sqlserver-password"
}

variable "offset_db_password_secret_id" {
  description = "Secret Manager secret ID containing the offset DB password. Create the secret version outside this module or import it."
  type        = string
  default     = "offset-db-password"
}

variable "create_secrets" {
  description = "Whether Terraform should create Secret Manager secret containers. Secret values are not managed here."
  type        = bool
  default     = true
}

variable "cloud_run_cpu" {
  description = "CPU allocated to the Cloud Run container."
  type        = string
  default     = "1"
}

variable "cloud_run_memory" {
  description = "Memory allocated to the Cloud Run container."
  type        = string
  default     = "1Gi"
}

variable "min_instance_count" {
  description = "Minimum Cloud Run instances. Use 1 for continuous CDC capture."
  type        = number
  default     = 1
}

variable "max_instance_count" {
  description = "Maximum Cloud Run instances. Use 1 unless the CDC design explicitly supports multiple instances."
  type        = number
  default     = 1
}

variable "ingress" {
  description = "Cloud Run ingress setting."
  type        = string
  default     = "INGRESS_TRAFFIC_INTERNAL_ONLY"
}

variable "vpc_connector_name" {
  description = "Optional Serverless VPC Access connector name. Leave null if SQL Server is publicly reachable or private networking is not needed."
  type        = string
  default     = null
}

variable "vpc_egress" {
  description = "Cloud Run VPC egress setting when vpc_connector_name is provided."
  type        = string
  default     = "PRIVATE_RANGES_ONLY"
}

variable "labels" {
  description = "Labels to apply to created resources."
  type        = map(string)
  default = {
    app = "debezium-cdc"
  }
}

variable "dataflow_service_account_id" {
  description = "Service account ID for the Dataflow pipeline."
  type        = string
  default     = "dataflow-cdc-sa"
}

variable "dataflow_bucket_name" {
  description = "Cloud Storage bucket for Dataflow staging and temp files. Must be globally unique. If null, a project-based name is used."
  type        = string
  default     = null
}

variable "dataflow_bucket_location" {
  description = "Location for the Dataflow staging bucket."
  type        = string
  default     = "AU"
}

variable "bigquery_dataset_id" {
  description = "BigQuery dataset for processed CDC events."
  type        = string
  default     = "cdc_dataset"
}

variable "bigquery_table_id" {
  description = "BigQuery table for processed CDC events."
  type        = string
  default     = "cdc_events"
}
