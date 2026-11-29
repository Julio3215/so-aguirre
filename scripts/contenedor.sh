#!/usr/bin/env bash
set -euo pipefail

docker rm -f estado-c 2>/dev/null || true

docker run -d \
  --name estado-c \
  --restart unless-stopped \
  --user 65534:65534 \
  --cap-drop ALL \
  --read-only \
  --security-opt no-new-privileges:true \
  --memory 128m \
  --cpus 0.50 \
  --pids-limit 20 \
  --tmpfs /tmp:rw,noexec,nosuid,nodev,size=16m \
  -v /srv/estado:/app:ro \
  -w /app \
  -p 127.0.0.1:8081:8080 \
  python:3.12-alpine \
  python3 -m http.server 8080
