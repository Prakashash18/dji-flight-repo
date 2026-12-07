#!/bin/bash
# Cloud Run entrypoint. The bucket is mounted at $DATA_DIR (default /data):
#   assets/  sample.mp4, sample_preview.mp4   (large, so not baked into the image)
#   models/  beach_litter.pt
#   state/   last finished patrol, its frames and crops, kept across scale-to-zero
set -u
DATA="${DATA_DIR:-/data}"
STATIC=/app/backend/static
for f in sample.mp4 sample_preview.mp4; do
  if [ -f "$DATA/assets/$f" ] && [ ! -e "$STATIC/$f" ]; then
    ln -s "$DATA/assets/$f" "$STATIC/$f"
  fi
done
mkdir -p "$DATA/state/mission_store" "$DATA/state/frame_cache" "$DATA/state/crop_cache" 2>/dev/null || true

cd /app/backend
exec uvicorn main:app --host 0.0.0.0 --port "${PORT:-8080}" \
     --proxy-headers --forwarded-allow-ips='*' --timeout-keep-alive 75
