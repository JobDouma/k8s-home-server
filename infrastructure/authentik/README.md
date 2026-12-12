# Authentik

Self-hosted identity provider for the homelab, deployed as a Docker Compose
stack on an Ubuntu VM at `10.10.10.40`. Applications are managed via
**blueprints** (YAML) so the Git repo is the single source of truth.

## Repository layout

    .
    ├── blueprints/              # Authentik blueprints (declarative app config)
    │   ├── dashy.yaml
    │   ├── qbittorrent.yaml
    │   ├── blocky.yaml
    │   ├── radarr.yaml
    │   ├── sonarr.yaml
    │   ├── prowlarr.yaml
    │   └── zz-embedded-outposts.yaml   # outpost → provider wiring (sorts last)
    ├── vm/                      # everything that runs on the VM
    │   ├── docker-compose.yml
    │   ├── deploy.sh
    │   └── .env.example
    ├── setup-ssh.sh             # one-time: generate + install SSH key
    ├── sync-and-deploy.sh       # daily driver: rsync + remote deploy
    └── .gitignore

On the VM the layout becomes `~/authentik/` with `blueprints/`, `docker-compose.yml`,
`deploy.sh`, and a locally-managed `.env` — nothing else.

## Prerequisites

- Local: `rsync`, `ssh`, `ssh-keygen`
- VM: Ubuntu 24.04+, Docker Engine + Compose v2 (installed by cloud-init)
- Passwordless SSH to `job@10.10.10.40` (see below)

## First-time setup

### 1. SSH key + login

    ./setup-ssh.sh

This generates `~/.ssh/authentik_vm` (ed25519, no passphrase), installs the
public key on the VM, and verifies passwordless login. Idempotent — safe to
re-run.

Optional, for `ssh authentik` shortcuts, add to `~/.ssh/config`:

    Host authentik
        HostName 10.10.10.40
        User job
        IdentityFile ~/.ssh/authentik_vm
        IdentitiesOnly yes

### 2. Local secrets

    cp vm/.env.example vm/.env

Fill in:

    AUTHENTIK_SECRET_KEY=$(openssl rand -base64 48)
    AUTHENTIK_POSTGRESQL__PASSWORD=$(openssl rand -base64 24)

`vm/.env` is **never synced** to the VM by rsync. It is only copied over once,
on the very first deploy, when the remote `~/authentik/.env` does not yet
exist. After that, the remote file is the source of truth for secrets.

### 3. Deploy

    ./sync-and-deploy.sh

What it does:

1. Ensures `~/authentik/{,blueprints}` exists on the VM
2. `rsync --delete` local `blueprints/` → remote (removed files are pruned)
3. `rsync --delete` local `vm/` → remote `~/authentik/` (excludes `.env`,
   `.env.example`, `*.log`)
4. Bootstraps remote `.env` **only** if missing
5. Runs `vm/deploy.sh` on the VM: `compose pull && up -d` →
   `restart authentik-worker` (triggers blueprint reconciler) → healthcheck

Open <http://10.10.10.40:9000> and complete the bootstrap wizard the first
time.

## Adding a new application

Say you want forward-auth for `nextcloud.lan`:

1. Create `blueprints/nextcloud.yaml` — proxy provider + core application:

        version: 1
        metadata:
          name: "Nextcloud Forward Auth"
          labels:
            blueprints.goauthentik.io/instantiate: "true"

        entries:
          - model: authentik_providers_proxy.proxyprovider
            id: nextcloud-provider
            state: present
            identifiers:
              name: nextcloud-provider
            attrs:
              name: nextcloud-provider
              mode: forward_single
              external_host: "https://nextcloud.lan"
              authorization_flow: !Find [authentik_flows.flow, [slug, default-provider-authorization-implicit-consent]]
              invalidation_flow: !Find [authentik_flows.flow, [slug, default-provider-invalidation-flow]]

          - model: authentik_core.application
            id: nextcloud-app
            state: present
            identifiers:
              slug: nextcloud
            attrs:
              name: Nextcloud
              provider: !Find [authentik_providers_proxy.proxyprovider, [name, nextcloud-provider]]
              meta_launch_url: "https://nextcloud.lan"

2. Append the new provider to
   `blueprints/zz-embedded-outposts.yaml` under `providers:` — otherwise the
   app exists but isn't proxied by the embedded outpost.

3. Commit and deploy:

        git add blueprints/
        git commit -m "add nextcloud app"
        ./sync-and-deploy.sh

### Removing an application

`rsync --delete` removes the blueprint file on the VM, but Authentik will
**not** delete the provider/application just because the file is gone — it
simply stops reconciling it. To remove cleanly:

1. Change the provider and application entries to `state: absent`.
2. Deploy. Blueprints flip them to deleted.
3. Then `git rm blueprints/nextcloud.yaml` and remove its reference from
   `zz-embedded-outposts.yaml`.
4. Deploy again.

## Blueprint ordering

Blueprints are processed alphabetically by filename. Because
`zz-embedded-outposts.yaml` uses `!Find` on every provider, those providers
must exist by the time it's processed. The `zz-` prefix ensures it runs last.
If you ever see an outpost missing providers after a deploy, one extra
`docker compose restart authentik-worker` on the VM converges everything.

## Secrets rotation

`vm/.env` is intentionally excluded from `rsync`. To rotate:

    ssh -i ~/.ssh/authentik_vm job@10.10.10.40 \
      'cd ~/authentik && vi .env && ./deploy.sh'

Or edit `~/authentik/.env` directly and re-run `deploy.sh`. **Never** copy a
new local `.env` up — the sync script won't do it either after the first
bootstrap.

## Operational cheat sheet

    # Deploy (normal workflow)
    ./sync-and-deploy.sh

    # Deploy to a different host / path
    VM_HOST=authentik VM_DIR=/opt/authentik ./sync-and-deploy.sh

    # Health
    ssh -i ~/.ssh/authentik_vm job@10.10.10.40 \
      'curl -fsS http://127.0.0.1:9000/-/health/live/ && echo ok'

    # Logs
    ssh -i ~/.ssh/authentik_vm job@10.10.10.40 \
      'cd ~/authentik && docker compose logs -f authentik-worker'

    # Blueprint reconciliation status
    ssh -i ~/.ssh/authentik_vm job@10.10.10.40 \
      'cd ~/authentik && docker compose logs --tail=200 authentik-worker | grep -i blueprint'

    # Restart only the worker (re-runs blueprint reconciler)
    ssh -i ~/.ssh/authentik_vm job@10.10.10.40 \
      'cd ~/authentik && docker compose restart authentik-worker'

## Troubleshooting

| Symptom | Likely cause | Fix |
| --- | --- | --- |
| `rsync: mkdir ... failed: No such file or directory` | Parent dir missing on VM | Script has `mkdir -p` — ensure it's the current version |
| `default-provider-authorization-implicit-consent` not found | Default flow was renamed or deleted | Update `!Find [authentik_flows.flow, [slug, ...]]` in every blueprint |
| App exists but not reachable via outpost | Provider missing from outpost `providers:` list | Append it to `zz-embedded-outposts.yaml` and redeploy |
| Worker logs `blueprint ... failed` on startup | Bad YAML / unresolved `!Find` | Check `docker compose logs authentik-worker`; fix the blueprint and redeploy |
| Authentik "did not become healthy in time" | VM out of RAM or DB not migrated | `docker compose logs authentik-server`, check `docker stats` |

## Memory footprint

Roughly reserved per container (`mem_limit`):

| Service | Limit | Reserved |
| --- | --- | --- |
| authentik-server | 768 MB | 256 MB |
| authentik-worker | 1024 MB | 384 MB |
| postgres | 384 MB | 128 MB |
| redis | 128 MB | 32 MB |

Total ceiling ~2.3 GB; typical steady-state ~800 MB. Fits comfortably in a
2 vCPU / 2 GB VM if you have swap, or any 4 GB VM headroom.