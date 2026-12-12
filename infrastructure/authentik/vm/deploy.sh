#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

ENV_FILE="${REPO_DIR}/.env"

if ! command -v docker >/dev/null 2>&1; then
  echo "ERROR: docker is not installed or not in PATH."
  exit 1
fi

if ! docker compose version >/dev/null 2>&1; then
  echo "ERROR: docker compose v2 is not available."
  exit 1
fi

if [[ ! -f "$ENV_FILE" ]]; then
  echo "ERROR: .env not found. Copy .env.local to .env and fill in the values."
  exit 1
fi

if ! grep -q '^AUTHENTIK_POSTGRESQL__PASSWORD=.' "$ENV_FILE"; then
  echo "ERROR: AUTHENTIK_POSTGRESQL__PASSWORD is missing or empty in .env"
  exit 1
fi

if ! grep -q '^AUTHENTIK_SECRET_KEY=.' "$ENV_FILE"; then
  echo "ERROR: AUTHENTIK_SECRET_KEY is missing or empty in .env"
  exit 1
fi

echo "==> Creating blueprints directory if missing"
mkdir -p blueprints

echo "==> Pulling latest images"
docker compose pull

echo "==> Starting Authentik stack"
docker compose up -d --remove-orphans

echo "==> Restarting worker so blueprints are reloaded"
docker compose restart authentik-worker >/dev/null

echo "==> Waiting for Authentik server health"
for _ in $(seq 1 60); do
  if curl -fsS http://127.0.0.1:9000/-/health/live/ >/dev/null 2>&1; then
    echo "Authentik is healthy."
    break
  fi
  sleep 5
done

if ! curl -fsS http://127.0.0.1:9000/-/health/live/ >/dev/null 2>&1; then
  echo "ERROR: Authentik did not become healthy in time."
  docker compose ps
  docker compose logs --tail=100 authentik-server
  exit 1
fi

echo "==> Status"
docker compose ps

IP="$(hostname -I | awk '{print $1}')"

echo ""
echo "Done."
echo "  UI:      http://${IP}:9000"
echo "  Logs:    docker compose logs -f authentik-server"
echo "  Worker:  docker compose logs -f authentik-worker"
echo "  Health:  curl -fsS http://127.0.0.1:9000/-/health/live/ && echo ok"