#!/usr/bin/env bash
# Build and deploy Coastal Patrol to Cloud Run with one GPU. Run from the repo
# root in Cloud Shell:   ./deploy/cloudrun/deploy.sh
#
# Scales to zero: nothing is billed while nobody is using it. One instance at
# most, because a patrol owns the GPU and two would fight over it.
set -euo pipefail
PROJECT="${PROJECT:-$(gcloud config get-value project 2>/dev/null)}"
REGION="${REGION:-asia-southeast1}"
SERVICE="${SERVICE:-coastal-patrol}"
BUCKET="${BUCKET:-${PROJECT}-coastal-patrol}"
GPU_TYPE="${GPU_TYPE:-nvidia-l4}"            # or nvidia-rtx-pro-6000 (needs 20 CPU / 80Gi)
CPU="${CPU:-4}"; MEMORY="${MEMORY:-16Gi}"
IMAGE="${REGION}-docker.pkg.dev/${PROJECT}/coastal-patrol/app:latest"

say() { printf "\n\033[1m==> %s\033[0m\n" "$1"; }

say "APIs"
gcloud services enable run.googleapis.com cloudbuild.googleapis.com \
  artifactregistry.googleapis.com secretmanager.googleapis.com --project "$PROJECT"

say "Image registry"
gcloud artifacts repositories describe coastal-patrol --location "$REGION" --project "$PROJECT" >/dev/null 2>&1 \
  || gcloud artifacts repositories create coastal-patrol --repository-format=docker \
       --location "$REGION" --project "$PROJECT"

say "Station key (Secret Manager)"
# Generated here and never printed. Read it in the console under Secret Manager
# -> station-key, or replace it:  echo -n NEWKEY | gcloud secrets versions add station-key --data-file=-
if ! gcloud secrets describe station-key --project "$PROJECT" >/dev/null 2>&1; then
  openssl rand -hex 12 | tr -d '\n' | gcloud secrets create station-key --data-file=- --project "$PROJECT"
fi
SA="$(gcloud projects describe "$PROJECT" --format='value(projectNumber)')-compute@developer.gserviceaccount.com"
gcloud secrets add-iam-policy-binding station-key --member "serviceAccount:$SA" \
  --role roles/secretmanager.secretAccessor --project "$PROJECT" >/dev/null
gcloud storage buckets add-iam-policy-binding "gs://$BUCKET" --member "serviceAccount:$SA" \
  --role roles/storage.objectAdmin >/dev/null

if [ "${SKIP_BUILD:-0}" != "1" ]; then
  say "Build (Cloud Build, ~10-15 min the first time)"
  gcloud builds submit --config deploy/cloudrun/cloudbuild.yaml --project "$PROJECT" \
    --substitutions "_IMAGE=$IMAGE" .
fi

say "Deploy"
gcloud run deploy "$SERVICE" --project "$PROJECT" --region "$REGION" --image "$IMAGE" \
  --gpu 1 --gpu-type "$GPU_TYPE" --no-gpu-zonal-redundancy \
  --cpu "$CPU" --memory "$MEMORY" --no-cpu-throttling \
  --min-instances 0 --max-instances 1 --concurrency 80 --timeout 3600 \
  --execution-environment gen2 --allow-unauthenticated \
  --add-volume "name=data,type=cloud-storage,bucket=$BUCKET" \
  --add-volume-mount "volume=data,mount-path=/data" \
  --set-secrets "STATION_KEY=station-key:latest" \
  --set-env-vars "DATA_DIR=/data,MODELS_DIR=/data/models,LOCAL_STORE_DIR=/data/state/mission_store,FRAMES_DIR=/data/state/frame_cache,CROP_CACHE_DIR=/data/state/crop_cache,INFERENCE_WORKERS=2,TRUST_FORWARDED_HOST=1,STATION_HOST=station.coastalpatrol.app"

URL="$(gcloud run services describe "$SERVICE" --region "$REGION" --project "$PROJECT" --format 'value(status.url)')"
say "Live at $URL"
echo "    station: $URL/api/dashboard"
echo "    demo:    $URL/api/demo"
