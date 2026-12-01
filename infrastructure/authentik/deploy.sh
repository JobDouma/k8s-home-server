#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$REPO_DIR"

ENV_FILE="${REPO_DIR}/.env"

if [[ ! -f "$ENV_FILE" ]]; then
  echo "ERROR: .env not found. Copy .env.local to .env and fill in the values."
  exit 1
fi

# Basic sanity check
if ! grep -q '^AUTHENTIK_POSTGRESQL__PASSWORD=.' "$ENV_FILE"; then
  echo "ERROR: AUTHENTIK_POSTGRESQL__PASSWORD is missing or empty in .env"
  exit 1
fi

if ! grep -q '^AUTHENTIK_SECRET_KEY=.' "$ENV_FILE"; then
  echo "ERROR: AUTHENTIK_SECRET_KEY is missing or empty in .env"
  exit 1
fi

echo "==> Creating blueprints directory (if missing)"
mkdir -p blueprints

echo "==> Pulling latest images"
docker compose pull

echo "==> Starting stack"
docker compose up -d --remove-orphans

echo "==> Status"
docker compose ps

echo ""
echo "Done."
echo "  UI:        http://$(hostname -I | awk '{print $1}'):9000"
echo "  Logs:      docker compose logs -f authentik-server"
echo "  Health:    curl -fsS http://127.0.0.1:9000/-/health/live/ && echo ok"