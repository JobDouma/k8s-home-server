# Disaster Recovery

## Recovery prerequisites

Maintain offline or independently accessible copies of:

- Proxmox backup configuration
- Talos machine configurations
- Kubernetes bootstrap information
- OpenTofu state and configuration
- SOPS decryption keys
- Longhorn backups
- DNS and networking configuration
- Certificate authority recovery material

## Recovery order

1. Physical infrastructure
2. Proxmox
3. Talos
4. Kubernetes control plane
5. Cilium networking
6. Storage
7. FluxCD
8. Applications

## Validation

Verify application health, persistent data, DNS,
TLS certificates and authentication after recovery.
