# k8s-home-server

3-node Talos Kubernetes homelab on Proxmox, managed with Flux GitOps and OpenTofu.

## Stack

| Layer | Tool |
|---|---|
| Hosts / OS | Proxmox, Talos Linux |
| Provisioning | OpenTofu (`infrastructure/proxmox`, `infrastructure/opnsense`) |
| GitOps | Flux |
| Network | Cilium (CNI, L2 load balancer, Hubble), Traefik, OPNsense |
| DNS | OPNsense Unbound (`*.lan`), Blocky (ad blocking) |
| Certificates / SSO | cert-manager (internal CA), Authentik (VM) |
| Storage | Longhorn, TrueNAS NFS, local-path |
| Remote access | Tailscale |
| Updates / CI | Renovate, Gitleaks, Grype |

## Apps

- **Media:** Jellyfin, Jellyseerr, Sonarr, Radarr, Prowlarr, qBittorrent, Recyclarr, FlareSolverr
- **Personal:** Immich, Joplin, FreshRSS, Dashy
- **Platform:** Blocky, Longhorn UI, Hubble, Reloader, Renovate

Web apps are at `https://<name>.lan`. Install `homelab-ca.crt` to trust them.

## Network

| VLAN | Subnet |
|---|---|
| Management | 10.10.10.0/24 |
| IoT | 10.10.20.0/24 |
| Home | 10.10.30.0/24 |
| Guest | 10.10.40.0/24 |
| Camera | 10.10.50.0/24 |

| Address | Service |
|---|---|
| 10.10.10.1 | OPNsense |
| 10.10.10.10 | TrueNAS |
| 10.10.10.15 | Home Assistant |
| 10.10.10.53 | Blocky |
| 10.10.10.100 | Traefik |
| 10.10.10.210:8096 | Jellyfin (plain HTTP, for the TV) |

## Common tasks

```bash
export KUBECONFIG=$PWD/infrastructure/proxmox/kubeconfig
flux get all -A
flux reconcile kustomization flux-system --with-source
(cd infrastructure/opnsense && tofu plan)   # read before applying
```

**New app:** add it under `apps/`, list it in `apps/kustomization.yaml`, add its name in `infrastructure/opnsense/dns.tf`, then run `tofu apply` and push.

## Secrets

Encrypted with SOPS and age. The private key is not in Git; keep an offline copy.

## Backups

Longhorn backs up its volumes to TrueNAS nightly at 02:00 and keeps 7. Photos on TrueNAS have daily snapshots, but there is no off-box copy yet.
