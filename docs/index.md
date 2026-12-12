# Homelab Documentation

Welcome to the operational documentation for the homelab.

This repository is the source of truth for infrastructure configuration,
Kubernetes deployments, architectural decisions and operational procedures.

## Infrastructure overview

The environment consists of:

- Proxmox VE for virtualization
- OpenTofu for infrastructure provisioning
- OPNsense for routing and firewall management
- Horaco switch configuration managed through OpenTofu
- Talos Linux for Kubernetes nodes
- Kubernetes for application orchestration
- FluxCD for GitOps reconciliation

## Kubernetes platform

| Component | Responsibility |
|---|---|
| Talos Linux | Kubernetes operating system |
| Cilium | Container networking |
| Traefik | Ingress and HTTP routing |
| cert-manager | Certificate lifecycle |
| FluxCD | GitOps reconciliation |
| CoreDNS | Cluster DNS |
| Tailscale | Remote access |
| TrueNAS NFS | External storage integration |

## Documentation principles

1. Document actual deployed infrastructure.
2. Keep configuration and documentation in Git.
3. Record architectural decisions as ADRs.
4. Never store plaintext credentials in documentation.
5. Document recovery procedures before they are needed.
6. Keep critical recovery material outside Kubernetes.

## Documentation sections

- [Architecture](architecture.md)
- [Infrastructure](infrastructure/proxmox.md)
- [Kubernetes](kubernetes/overview.md)
- [Security](security/overview.md)
- [Inventory](inventory.md)
- [Operations](operations/maintenance.md)
- [Recovery](recovery.md)
- [Architecture Decision Records](adr/README.md)
