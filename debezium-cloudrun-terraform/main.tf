locals {
  service_account_id          = "debezium-server-sa"
  dataflow_bucket_name     = coalesce(var.dataflow_bucket_name, "${var.project_id}-dataflow-cdc-staging")

  cloud_run_env = {
    GCP_PROJECT_ID                 = var.project_id
    SQLSERVER_HOST                 = var.sqlserver_host
    SQLSERVER_PORT                 = tostring(var.sqlserver_port)
    SQLSERVER_USER                 = var.sqlserver_user
    SQLSERVER_DATABASE             = var.sqlserver_database
    SQLSERVER_TABLE_INCLUDE_LIST   = var.sqlserver_table_include_list
    DEBEZIUM_TOPIC_PREFIX          = var.debezium_topic_prefix
    PUBSUB_TOPIC_NAME              = google_pubsub_topic.cdc_events.name
    OFFSET_DB_URL                  = var.offset_db_url
    OFFSET_DB_USER                 = var.offset_db_user
  }
}

resource "google_project_service" "required" {
  for_each = toset([
    "run.googleapis.com",
    "pubsub.googleapis.com",
    "secretmanager.googleapis.com",
    "artifactregistry.googleapis.com",
    "cloudbuild.googleapis.com",
    "dataflow.googleapis.com",
    "bigquery.googleapis.com",
    "storage.googleapis.com"
  ])

  project            = var.project_id
  service            = each.key
  disable_on_destroy = false
}

resource "google_service_account" "debezium" {
  account_id   = local.service_account_id
  display_name = "Debezium Server Cloud Run service account"
  description  = "Service account used by Debezium Server on Cloud Run."

  depends_on = [google_project_service.required]
}

resource "google_project_iam_member" "pubsub_publisher" {
  project = var.project_id
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:${google_service_account.debezium.email}"
}

resource "google_project_iam_member" "secret_accessor" {
  project = var.project_id
  role    = "roles/secretmanager.secretAccessor"
  member  = "serviceAccount:${google_service_account.debezium.email}"
}

resource "google_pubsub_topic" "cdc_events" {
  name   = var.pubsub_topic_name
  labels = var.labels

  depends_on = [google_project_service.required]
}

resource "google_pubsub_topic" "deadletter" {
  name   = var.deadletter_topic_name
  labels = var.labels

  depends_on = [google_project_service.required]
}

resource "google_pubsub_subscription" "cdc_events" {
  name  = var.pubsub_subscription_name
  topic = google_pubsub_topic.cdc_events.name

  ack_deadline_seconds       = 60
  message_retention_duration = "604800s"

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.deadletter.id
    max_delivery_attempts = 5
  }

  labels = var.labels
}

resource "google_secret_manager_secret" "sqlserver_password" {
  count     = var.create_secrets ? 1 : 0
  secret_id = var.sqlserver_password_secret_id
  labels    = var.labels

  replication {
    auto {}
  }

  depends_on = [google_project_service.required]
}

resource "google_secret_manager_secret" "offset_db_password" {
  count     = var.create_secrets ? 1 : 0
  secret_id = var.offset_db_password_secret_id
  labels    = var.labels

  replication {
    auto {}
  }

  depends_on = [google_project_service.required]
}

resource "google_cloud_run_v2_service" "debezium_server" {
  name     = var.service_name
  location = var.region
  ingress  = var.ingress
  labels   = var.labels

  template {
    service_account = google_service_account.debezium.email

    scaling {
      min_instance_count = var.min_instance_count
      max_instance_count = var.max_instance_count
    }

    dynamic "vpc_access" {
      for_each = var.vpc_connector_name == null ? [] : [1]
      content {
        connector = var.vpc_connector_name
        egress    = var.vpc_egress
      }
    }

    containers {
      image = var.image_uri

      ports {
        container_port = 8080
      }

      resources {
        limits = {
          cpu    = var.cloud_run_cpu
          memory = var.cloud_run_memory
        }

        # Keeps CPU allocated outside request processing, which is important for a continuous CDC process.
        cpu_idle = false
      }

      dynamic "env" {
        for_each = local.cloud_run_env
        content {
          name  = env.key
          value = env.value
        }
      }

      env {
        name = "SQLSERVER_PASSWORD"
        value_source {
          secret_key_ref {
            secret  = var.sqlserver_password_secret_id
            version = "latest"
          }
        }
      }

      env {
        name = "OFFSET_DB_PASSWORD"
        value_source {
          secret_key_ref {
            secret  = var.offset_db_password_secret_id
            version = "latest"
          }
        }
      }
    }
  }

  depends_on = [
    google_project_iam_member.pubsub_publisher,
    google_project_iam_member.secret_accessor,
    google_pubsub_subscription.cdc_events,
    google_project_service.required
  ]
}

# Dataflow pipeline service account and supporting resources.
resource "google_service_account" "dataflow" {
  account_id   = var.dataflow_service_account_id
  display_name = "CDC Dataflow pipeline service account"
  description  = "Service account used by the Apache Beam pipeline running on Cloud Dataflow."

  depends_on = [google_project_service.required]
}

resource "google_project_iam_member" "dataflow_worker" {
  project = var.project_id
  role    = "roles/dataflow.worker"
  member  = "serviceAccount:${google_service_account.dataflow.email}"
}

resource "google_project_iam_member" "dataflow_pubsub_subscriber" {
  project = var.project_id
  role    = "roles/pubsub.subscriber"
  member  = "serviceAccount:${google_service_account.dataflow.email}"
}

resource "google_project_iam_member" "dataflow_pubsub_publisher" {
  project = var.project_id
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:${google_service_account.dataflow.email}"
}

resource "google_project_iam_member" "dataflow_bigquery_data_editor" {
  project = var.project_id
  role    = "roles/bigquery.dataEditor"
  member  = "serviceAccount:${google_service_account.dataflow.email}"
}

resource "google_project_iam_member" "dataflow_storage_object_admin" {
  project = var.project_id
  role    = "roles/storage.objectAdmin"
  member  = "serviceAccount:${google_service_account.dataflow.email}"
}

resource "google_storage_bucket" "dataflow_staging" {
  name                        = local.dataflow_bucket_name
  location                    = var.dataflow_bucket_location
  uniform_bucket_level_access = true
  labels                      = var.labels

  depends_on = [google_project_service.required]
}

resource "google_bigquery_dataset" "cdc" {
  dataset_id = var.bigquery_dataset_id
  location   = var.dataflow_bucket_location
  labels     = var.labels

  depends_on = [google_project_service.required]
}

resource "google_bigquery_table" "cdc_events" {
  dataset_id = google_bigquery_dataset.cdc.dataset_id
  table_id   = var.bigquery_table_id

  schema = jsonencode([
    { name = "event_id", type = "STRING", mode = "NULLABLE" },
    { name = "operation", type = "STRING", mode = "NULLABLE" },
    { name = "database_name", type = "STRING", mode = "NULLABLE" },
    { name = "schema_name", type = "STRING", mode = "NULLABLE" },
    { name = "table_name", type = "STRING", mode = "NULLABLE" },
    { name = "event_ts_ms", type = "INTEGER", mode = "NULLABLE" },
    { name = "source_ts_ms", type = "INTEGER", mode = "NULLABLE" },
    { name = "before_json", type = "STRING", mode = "NULLABLE" },
    { name = "after_json", type = "STRING", mode = "NULLABLE" },
    { name = "record_json", type = "STRING", mode = "NULLABLE" },
    { name = "source_json", type = "STRING", mode = "NULLABLE" },
    { name = "raw_message", type = "STRING", mode = "NULLABLE" },
    { name = "processed_at", type = "TIMESTAMP", mode = "NULLABLE" }
  ])

  labels = var.labels
}
