# Coastal Patrol on Google Cloud Run with an NVIDIA L4 (or RTX PRO 6000).
# Build from the repo root:  gcloud builds submit --config deploy/cloudrun/cloudbuild.yaml
#
# The base image's torch is the CUDA build; nothing below may replace it. Same
# rule as deploy/runpod-setup.sh: ultralytics goes in with --no-deps because left
# alone it resolves a generic torch of its own choosing.
FROM pytorch/pytorch:2.8.0-cuda12.8-cudnn9-runtime

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    YOLO_CONFIG_DIR=/tmp/Ultralytics \
    MPLCONFIGDIR=/tmp/matplotlib

RUN apt-get update && apt-get install -y --no-install-recommends \
        libgl1 libglib2.0-0 libgomp1 ffmpeg curl \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app
COPY deploy/requirements-runpod.txt /tmp/requirements.txt
RUN python -c 'import torch; print(torch.__version__)' > /tmp/torch_before \
 && pip install --no-cache-dir -r /tmp/requirements.txt \
 && pip install --no-cache-dir --no-deps ultralytics \
 && pip install --no-cache-dir "pillow>=10" "pyyaml>=6" "requests>=2.31" "scipy>=1.10" \
        "tqdm>=4" "psutil>=5.9" "matplotlib>=3.7" "seaborn>=0.12" py-cpuinfo ultralytics-thop \
 && python -c 'import torch; print(torch.__version__)' > /tmp/torch_after \
 && diff /tmp/torch_before /tmp/torch_after \
 && python -c 'import cv2, ultralytics, sahi, fastapi, reportlab, qrcode; print("imports ok")'

COPY backend/ /app/backend/
COPY deploy/cloudrun/start.sh /app/start.sh
RUN chmod +x /app/start.sh

EXPOSE 8080
CMD ["/app/start.sh"]
