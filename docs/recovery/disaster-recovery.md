# Disaster Recovery

## Recovery prerequisites

Maintain independent backups of:

- Proxmox configuration
- Talos machine configurations
- OpenTofu state
- SOPS decryption keys
- Kubernetes application data
- Longhorn backups
- DNS configuration
- PKI recovery material

## Recovery order

1. Physical infrastructure
2. Proxmox
3. Talos
4. Kubernetes
5. Networking
6. Storage
7. FluxCD
8. Applications

## Validation

Verify:

- Kubernetes node health
- Application availability
- Persistent data
- DNS resolution
- TLS certificates
- Authentication
