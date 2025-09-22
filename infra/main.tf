
provider "google" {
  project = var.project_id
  region  = var.region
}

resource "google_project_service" "required" {
  for_each = toset([
    "run.googleapis.com",
    "sqladmin.googleapis.com",
    "artifactregistry.googleapis.com",
    "secretmanager.googleapis.com",
    "iam.googleapis.com",
  ])
  service = each.key
}

# Artifact Registry
resource "google_artifact_registry_repository" "docker" {
  provider = google
  project  = var.project_id
  location = var.region
  repository_id = "inova-docker"
  format = "DOCKER"
}

# Cloud SQL (Postgres)
resource "google_sql_database_instance" "postgres" {
  name = "inova-postgres"
  database_version = "POSTGRES_14"
  region = var.region

  settings {
    tier = "db-f1-micro"
    availability_type = "ZONAL"
  }
}

resource "google_sql_database" "inova_db" {
  name = "inovadb"
  instance = google_sql_database_instance.postgres.name
}

resource "google_secret_manager_secret" "webhook_key" {
  secret_id = "webhook-api-key"
  replication {
    automatic = true
  }
}

# Add secret version with a value from TF var (or create later manually)
resource "google_secret_manager_secret_version" "webhook_key_ver" {
  secret      = google_secret_manager_secret.webhook_key.id
  secret_data = var.webhook_api_key
  depends_on = [google_secret_manager_secret.webhook_key]
}

# Cloud Run service (backend) - example snippet
# You will push a container to Artifact Registry; set image = "LOCATION-docker.pkg.dev/${var.project_id}/inova-docker/backend:latest"
resource "google_cloud_run_service" "backend" {
  name     = "inova-backend"
  location = var.region

  template {
    spec {
      containers {
        image = "LOCATION-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.docker.repository_id}/backend:latest"
        env {
          name  = "DB_HOST"
          value = google_sql_database_instance.postgres.connection_name  # you'll probably use Cloud SQL connector or host via PRIVATE_IP
        }
        env {
          name  = "DB_NAME"
          value = google_sql_database.inova_db.name
        }
        env {
          name  = "WEBHOOK_API_KEY"
          value_from {
            secret_key_ref {
              name = google_secret_manager_secret.webhook_key.secret_id
              key  = "latest"
            }
          }
        }
      }
      # Cloud SQL connection - annotation
      # See GCP Terraform docs for adding run.googleapis.com/cloudsql-instances annotation.
    }
  }

  traffics {
    percent         = 100
    latest_revision = true
  }

  autogenerate_revision_name = true
}

# IAM to allow unauthenticated (or restrict) - example:
resource "google_cloud_run_service_iam_member" "invoker" {
  service = google_cloud_run_service.backend.name
  location = google_cloud_run_service.backend.location
  role = "roles/run.invoker"
  member = "allUsers" # change to serviceAccount if you want private
}
