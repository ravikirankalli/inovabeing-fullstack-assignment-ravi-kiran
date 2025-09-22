# InovaBeing - Fullstack Challenge (Flutter + Dart + GCP)

## What is included
- backend: Dart (shelf) API with auth, campaigns, leads, webhook ingest, analytics
- frontend: Flutter Web app (login, campaigns, leads, dashboard, webhook settings)
- infra: Terraform for Cloud Run, Cloud SQL (Postgres), Secret Manager, Artifact Registry
- CI/CD: GitHub Actions workflow to build/push images and deploy to Cloud Run

## Local run (backend)
1. Set env vars: DB_HOST, DB_PORT, DB_NAME, DB_USER, DB_PASS, JWT_SECRET, WEBHOOK_API_KEY
2. `cd backend && dart pub get`
3. `dart run bin/server.dart`

## Local run (frontend)
1. `cd frontend`
2. `flutter pub get`
3. `flutter run -d chrome`

## Deploy
1. Setup GCP project + service account + enable APIs
2. Fill infra/terraform.tfvars
3. `cd infra && terraform init && terraform apply`
4. Configure GitHub Secrets: `GCP_SA_KEY`, `PROJECT_ID`, `REGION`
5. Push to `main` to trigger workflow

See full instructions in infra/README.md
