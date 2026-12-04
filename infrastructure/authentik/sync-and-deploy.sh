#!/usr/bin/env bash
# sync-and-deploy.sh — push blueprints + vm/ to the Authentik VM and deploy
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

VM_USER="${VM_USER:-job}"
VM_HOST="${VM_HOST:-10.10.10.40}"
VM_DIR="${VM_DIR:-/home/job/authentik}"
SSH_KEY="${SSH_KEY:-${AUTHENTIK_SSH_KEY:-$HOME/.ssh/authentik_vm}}"

SSH_OPTS=(-i "$SSH_KEY" -o StrictHostKeyChecking=accept-new -o BatchMode=yes)
RSYNC_SSH="ssh ${SSH_OPTS[*]}"

# --- preflight ---
[[ -f "$SSH_KEY" ]] || { echo "ERROR: SSH key not at $SSH_KEY — run ./setup-ssh.sh"; exit 1; }
command -v rsync >/dev/null || { echo "ERROR: rsync missing locally"; exit 1; }
[[ -d "$SCRIPT_DIR/blueprints" ]] || { echo "ERROR: blueprints/ missing"; exit 1; }
[[ -f "$SCRIPT_DIR/vm/docker-compose.yml" ]] || { echo "ERROR: vm/docker-compose.yml missing"; exit 1; }
[[ -f "$SCRIPT_DIR/vm/deploy.sh" ]] || { echo "ERROR: vm/deploy.sh missing"; exit 1; }

echo "==> Ensuring remote layout: $VM_USER@$VM_HOST:$VM_DIR"
ssh "${SSH_OPTS[@]}" "$VM_USER@$VM_HOST" "mkdir -p '$VM_DIR/blueprints'"

echo "==> Syncing blueprints (delete-orphans enabled)"
rsync -az --delete \
  -e "$RSYNC_SSH" \
  "$SCRIPT_DIR/blueprints/" "$VM_USER@$VM_HOST:$VM_DIR/blueprints/"

echo "==> Syncing vm/ (excluding .env and blueprints)"
rsync -az --delete \
  --exclude='.env' \
  --exclude='.env.example' \
  --exclude='*.log' \
  --exclude='/blueprints/' \
  -e "$RSYNC_SSH" \
  "$SCRIPT_DIR/vm/" "$VM_USER@$VM_HOST:$VM_DIR/"

# --- first-time .env bootstrap ---
# Look in vm/.env first (preferred), fall back to root .env (legacy).
LOCAL_ENV=""
for candidate in "$SCRIPT_DIR/vm/.env" "$SCRIPT_DIR/.env"; do
  if [[ -f "$candidate" ]]; then LOCAL_ENV="$candidate"; break; fi
done

if [[ -n "$LOCAL_ENV" ]]; then
  if ! ssh "${SSH_OPTS[@]}" "$VM_USER@$VM_HOST" "test -f '$VM_DIR/.env'"; then
    echo "==> First-time .env bootstrap from $LOCAL_ENV"
    rsync -az -e "$RSYNC_SSH" "$LOCAL_ENV" "$VM_USER@$VM_HOST:$VM_DIR/.env"
    ssh "${SSH_OPTS[@]}" "$VM_USER@$VM_HOST" "chmod 600 '$VM_DIR/.env'"
  else
    echo "==> Remote .env already present — leaving untouched"
  fi
else
  echo "==> No local .env found; ensure $VM_DIR/.env exists on the VM"
fi

echo "==> Running deploy.sh on VM"
ssh "${SSH_OPTS[@]}" "$VM_USER@$VM_HOST" \
  "cd '$VM_DIR' && chmod +x deploy.sh && ./deploy.sh"

echo
echo "Done. Verify blueprints:"
echo "  ssh -i $SSH_KEY $VM_USER@$VM_HOST 'cd $VM_DIR && docker compose logs --tail=80 authentik-worker | grep -i blueprint'"