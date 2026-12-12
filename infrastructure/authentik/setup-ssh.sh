#!/usr/bin/env bash
# setup-ssh.sh — run ONCE from your local workstation (WSL / Linux / macOS)
set -euo pipefail

VM_USER="${VM_USER:-job}"
VM_HOST="${VM_HOST:-10.10.10.40}"
KEY_PATH="${KEY_PATH:-$HOME/.ssh/authentik_vm}"

if [[ ! -f "$KEY_PATH" ]]; then
  echo "==> Generating ed25519 key at $KEY_PATH"
  ssh-keygen -t ed25519 -f "$KEY_PATH" -N "" -C "authentik-deploy@$(hostname)"
  chmod 600 "$KEY_PATH"
else
  echo "==> Reusing existing key at $KEY_PATH"
fi

echo "==> Installing public key on $VM_USER@$VM_HOST (will prompt for password)"
if command -v ssh-copy-id >/dev/null 2>&1; then
  ssh-copy-id -i "${KEY_PATH}.pub" "$VM_USER@$VM_HOST"
else
  cat "${KEY_PATH}.pub" | ssh "$VM_USER@$VM_HOST" \
    'umask 077 && mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys'
fi

echo "==> Verifying passwordless login"
ssh -i "$KEY_PATH" -o BatchMode=yes -o StrictHostKeyChecking=accept-new \
    "$VM_USER@$VM_HOST" 'echo "OK: logged into $(hostname) as $(whoami)"'

echo
echo "Done. Add this to your shell profile to make future runs easier:"
echo "  export AUTHENTIK_SSH_KEY=\"$KEY_PATH\""