# Authentik

Self-hosted identity provider for the homelab.

## Quick start (on the Authentik VM)

```bash
cd /path/to/infrastructure/authentik

# 1. Create secrets
cp .env.example .env
# edit .env and set:
#   AUTHENTIK_SECRET_KEY=$(openssl rand -base64 48)
#   AUTHENTIK_POSTGRESQL__PASSWORD=$(openssl rand -base64 24)

# 2. Deploy
./deploy.sh
```

Open http://:9000 and finish the bootstrap wizard.

## Blueprints

Place YAML blueprints in the blueprints/ folder.

They are automatically loaded by Authentik on startup / when the worker restarts.



---

### 6. What to change in the Proxmox Terraform

In `infrastructure/proxmox` keep the VM definition, but make the cloud-init **only** install Docker and create the user. Remove the Authentik compose/env writing from it.

Minimal cloud-init for the VM (replace the current one):

```hcl
# inside proxmox_virtual_environment_file.authentik_cloud_init
source_raw {
  file_name = "authentik-cloud-init.yaml"
  data = <<-EOT
    #cloud-config
    hostname: authentik
    manage_etc_hosts: true
    timezone: Europe/Amsterdam

    ssh_pwauth: true

    users:
      - name: ${var.authentik_vm_user}
        groups: [sudo, docker]
        sudo: ALL=(ALL) NOPASSWD:ALL
        shell: /bin/bash
        lock_passwd: false
        plain_text_passwd: "${var.authentik_vm_password}"
        ssh_authorized_keys:
          - ${var.authentik_vm_ssh_public_key}

    chpasswd:
      expire: false
      users:
        - name: ${var.authentik_vm_user}
          password: ${var.authentik_vm_password}
          type: text

    package_update: true
    packages:
      - qemu-guest-agent
      - curl
      - ca-certificates
      - git

    write_files:
      - path: /etc/ssh/sshd_config.d/99-enable-password.conf
        permissions: "0644"
        content: |
          PasswordAuthentication yes
          KbdInteractiveAuthentication yes

    runcmd:
      - systemctl enable --now qemu-guest-agent
      - systemctl restart ssh
      - curl -fsSL https://get.docker.com | sh
      - usermod -aG docker ${var.authentik_vm_user}
  EOT
}