#!/usr/bin/env bash
set -euo pipefail

mkdir -p docs/adr .github/workflows

cat > mkdocs.yml <<'EOF'
site_name: Homelab Documentation
site_description: Talos Kubernetes GitOps Homelab

theme:
  name: material
  features:
    - navigation.instant
    - navigation.tabs
    - navigation.sections
    - navigation.top
    - content.code.copy
    - search.suggest
    - search.highlight

plugins:
  - search

markdown_extensions:
  - admonition
  - tables
  - toc:
      permalink: true

nav:
  - Home: index.md
  - Architecture: architecture.md
  - Inventory: inventory.md
  - Recovery: recovery.md
  - Requirements: requirements.md
  - ADRs:
      - Overview: adr/README.md
      - ADR-0001 Talos: adr/0001-use-talos.md
      - ADR-0002 Flux: adr/0002-use-flux.md
      - ADR-0003 Cilium: adr/0003-use-cilium.md
      - ADR-0004 SOPS: adr/0004-use-sops.md
      - ADR-0005 Authentik: adr/0005-use-authentik.md
      - ADR-0006 Longhorn: adr/0006-use-longhorn.md
      - ADR-0007 OpenTofu: adr/0007-use-open-tofu.md
      - ADR-0008 Proxmox: adr/0008-use-proxmox.md
EOF

cat > docs/index.md <<'EOF'
# Homelab Documentation

This documentation is the single source of truth for the homelab environment.

## Goals

- Know what exists
- Know why it exists
- Know how to recover it
EOF

cat > docs/architecture.md <<'EOF'
# Architecture

OpenTofu
  ->
Proxmox
  ->
Talos
  ->
Kubernetes
  ->
Flux
  ->
Applications
EOF

cat > docs/inventory.md <<'EOF'
# Inventory

## Infrastructure

- Proxmox
- Talos
- Kubernetes
- FluxCD
EOF

cat > docs/recovery.md <<'EOF'
# Recovery

Document recovery procedures here.
EOF

cat > docs/requirements.md <<'EOF'
# Documentation Standards

For every major platform component create:

- ADR
- Recovery procedure
- Architecture notes
EOF

cat > docs/adr/README.md <<'EOF'
# Architecture Decision Records

Future-you remembers WHAT.

ADRs record WHY.
EOF

create_adr() {
  cat > "docs/adr/$1.md" <<EOF
# $2

## Status

Accepted

## Date

$(date +%F)

$3
EOF
}

create_adr "0001-use-talos" "ADR-0001 Use Talos Linux" "
## Context

Need a secure Kubernetes operating system.

## Decision

Use Talos Linux.

## Consequences

### Positive

- Immutable OS
- Reduced attack surface
- API driven management

### Negative

- No SSH
- Learning curve
"

create_adr "0002-use-flux" "ADR-0002 Use FluxCD" "
## Context

Need GitOps deployments.

## Decision

Use FluxCD.

## Consequences

### Positive

- Git as source of truth
- Continuous reconciliation

### Negative

- Requires Git discipline
"

create_adr "0003-use-cilium" "ADR-0003 Use Cilium" "
## Context

Need Kubernetes networking.

## Decision

Use Cilium.

## Consequences

### Positive

- eBPF
- Network policies
- Hubble

### Negative

- More complex than Flannel
"

create_adr "0004-use-sops" "ADR-0004 Use SOPS" "
## Context

Need encrypted secrets in Git.

## Decision

Use SOPS.

## Consequences

### Positive

- Git-friendly
- Secure secrets

### Negative

- Key management required
"

create_adr "0005-use-authentik" "ADR-0005 Use Authentik" "
## Context

Need centralized authentication.

## Decision

Use Authentik.

## Consequences

### Positive

- OIDC
- SAML
- Self-hosted

### Negative

- Additional critical service
"

create_adr "0006-use-longhorn" "ADR-0006 Use Longhorn" "
## Context

Need persistent Kubernetes storage.

## Decision

Use Longhorn.

## Consequences

### Positive

- Replication
- Backups

### Negative

- Storage overhead
"

create_adr "0007-use-open-tofu" "ADR-0007 Use OpenTofu" "
## Context

Need Infrastructure as Code.

## Decision

Use OpenTofu.

## Consequences

### Positive

- Terraform compatibility
- Open governance

### Negative

- Smaller ecosystem
"

create_adr "0008-use-proxmox" "ADR-0008 Use Proxmox" "
## Context

Need a virtualization platform.

## Decision

Use Proxmox.

## Consequences

### Positive

- Open source
- Strong API
- OpenTofu support

### Negative

- Smaller enterprise ecosystem than VMware
"

cat > .github/workflows/docs.yml <<'EOF'
name: docs

on:
  push:
    branches:
      - main
  pull_request:

jobs:
  build:
    runs-on: ubuntu-latest

    steps:
      - uses: actions/checkout@v4

      - uses: actions/setup-python@v5
        with:
          python-version: "3.12"

      - run: pip install mkdocs-material

      - run: mkdocs build --strict
EOF

echo
echo "Done."
echo
echo "Run:"
echo "chmod +x bootstrap-docs.sh"
echo "./bootstrap-docs.sh"
echo
echo "Then:"
echo "pip install mkdocs-material"
echo "mkdocs serve"
