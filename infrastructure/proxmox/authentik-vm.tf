# authentik-vm.tf
# Creates the Ubuntu VM and fully deploys Authentik (zero manual steps)

locals {
  authentik_dir = "/home/${var.authentik_vm_user}/authentik"
}

resource "proxmox_download_file" "ubuntu_cloud_image" {
  content_type        = "import"
  datastore_id        = var.iso_datastore_id
  node_name           = "pve-lenovo"
  file_name           = "ubuntu-24.04-server-cloudimg-amd64.qcow2"
  url                 = "https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"
  overwrite_unmanaged = true
}

resource "proxmox_virtual_environment_file" "authentik_cloud_init" {
  content_type = "snippets"
  datastore_id = var.snippets_datastore_id
  node_name    = "pve-lenovo"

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

        # docker-compose.yml
        - path: ${local.authentik_dir}/docker-compose.yml
          owner: ${var.authentik_vm_user}:${var.authentik_vm_user}
          permissions: "0644"
          content: |
            name: authentik

            services:
              authentik-server:
                image: ghcr.io/goauthentik/server:2026.8.1
                container_name: authentik-server
                restart: unless-stopped
                command: server
                env_file: .env
                environment:
                  AUTHENTIK_POSTGRESQL__HOST: postgres
                  AUTHENTIK_POSTGRESQL__PORT: 5432
                  AUTHENTIK_POSTGRESQL__NAME: authentik
                  AUTHENTIK_POSTGRESQL__USER: authentik
                  AUTHENTIK_REDIS__HOST: redis
                  AUTHENTIK_REDIS__PORT: 6379
                  AUTHENTIK_REDIS__DB: 0
                  AUTHENTIK_ERROR_REPORTING__ENABLED: "false"
                  AUTHENTIK_WEB__PATH: /
                volumes:
                  - ./blueprints:/blueprints/custom:ro
                  - authentik-media:/media
                ports:
                  - "9000:9000"
                  - "9443:9443"
                depends_on:
                  postgres:
                    condition: service_healthy
                  redis:
                    condition: service_healthy
                healthcheck:
                  test: ["CMD", "ak", "healthcheck"]
                  interval: 30s
                  timeout: 10s
                  retries: 5
                  start_period: 90s
                mem_limit: 768m
                mem_reservation: 256m

              authentik-worker:
                image: ghcr.io/goauthentik/server:2026.8.1
                container_name: authentik-worker
                restart: unless-stopped
                command: worker
                env_file: .env
                environment:
                  AUTHENTIK_POSTGRESQL__HOST: postgres
                  AUTHENTIK_POSTGRESQL__PORT: 5432
                  AUTHENTIK_POSTGRESQL__NAME: authentik
                  AUTHENTIK_POSTGRESQL__USER: authentik
                  AUTHENTIK_REDIS__HOST: redis
                  AUTHENTIK_REDIS__PORT: 6379
                  AUTHENTIK_REDIS__DB: 0
                  AUTHENTIK_ERROR_REPORTING__ENABLED: "false"
                volumes:
                  - ./blueprints:/blueprints/custom:ro
                  - authentik-media:/media
                depends_on:
                  postgres:
                    condition: service_healthy
                  redis:
                    condition: service_healthy
                mem_limit: 1024m
                mem_reservation: 384m

              postgres:
                image: postgres:16-alpine
                container_name: authentik-postgres
                restart: unless-stopped
                environment:
                  POSTGRES_USER: authentik
                  POSTGRES_PASSWORD: $${AUTHENTIK_POSTGRESQL__PASSWORD}
                  POSTGRES_DB: authentik
                volumes:
                  - authentik-postgres:/var/lib/postgresql/data
                healthcheck:
                  test: ["CMD-SHELL", "pg_isready -U authentik -d authentik"]
                  interval: 10s
                  timeout: 5s
                  retries: 5
                mem_limit: 384m
                mem_reservation: 128m

              redis:
                image: redis:alpine
                container_name: authentik-redis
                restart: unless-stopped
                command: redis-server --appendonly yes --save 60 1
                volumes:
                  - authentik-redis:/data
                healthcheck:
                  test: ["CMD", "redis-cli", "ping"]
                  interval: 10s
                  timeout: 5s
                  retries: 5
                mem_limit: 128m
                mem_reservation: 32m

            volumes:
              authentik-postgres:
              authentik-redis:
              authentik-media:

        # .env with secrets from Terraform
        - path: ${local.authentik_dir}/.env
          owner: ${var.authentik_vm_user}:${var.authentik_vm_user}
          permissions: "0600"
          content: |
            AUTHENTIK_SECRET_KEY=${var.authentik_secret_key}
            AUTHENTIK_POSTGRESQL__PASSWORD=${var.authentik_postgres_password}
            AUTHENTIK_POSTGRESQL__HOST=postgres
            AUTHENTIK_POSTGRESQL__PORT=5432
            AUTHENTIK_POSTGRESQL__NAME=authentik
            AUTHENTIK_POSTGRESQL__USER=authentik
            AUTHENTIK_REDIS__HOST=redis
            AUTHENTIK_REDIS__PORT=6379
            AUTHENTIK_REDIS__DB=0
            AUTHENTIK_ERROR_REPORTING__ENABLED=false
            AUTHENTIK_WEB__PATH=/
            AUTHENTIK_BOOTSTRAP_PASSWORD=${var.authentik_bootstrap_password}

      runcmd:
        - systemctl enable --now qemu-guest-agent
        - systemctl restart ssh
        - curl -fsSL https://get.docker.com | sh
        - usermod -aG docker ${var.authentik_vm_user}
        - mkdir -p ${local.authentik_dir}/blueprints
        - chown -R ${var.authentik_vm_user}:${var.authentik_vm_user} ${local.authentik_dir}
        # Start Authentik automatically
        - su - ${var.authentik_vm_user} -c "cd ${local.authentik_dir} && docker compose up -d"
    EOT
  }
}

resource "proxmox_virtual_environment_vm" "authentik" {
  name      = "authentik"
  vm_id     = 140
  node_name = "pve-lenovo"

  description = "Authentik (fully deployed by OpenTofu)"
  tags        = ["authentik", "docker", "terraform"]

  machine       = "q35"
  bios          = "seabios"
  boot_order    = ["scsi0"]
  scsi_hardware = "virtio-scsi-single"

  started         = true
  on_boot         = true
  stop_on_destroy = true

  agent {
    enabled = true
    timeout = "5m"
    wait_for_ip {
      disabled = true
    }
  }

  cpu {
    cores = 2
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = 4096
  }

  disk {
    datastore_id = var.vm_datastore_id
    interface    = "scsi0"
    import_from  = proxmox_download_file.ubuntu_cloud_image.id
    size         = 32
    iothread     = true
    discard      = "on"
    file_format  = "raw"
  }

  network_device {
    bridge   = local.proxmox_nodes["pve-lenovo"].bridge_name
    model    = "virtio"
    firewall = false
  }

  initialization {
    datastore_id = var.vm_datastore_id

    ip_config {
      ipv4 {
        address = "${var.authentik_vm_ip}/24"
        gateway = var.network_gateway
      }
    }

    dns {
      servers = ["10.10.10.1"]
    }

    user_data_file_id = proxmox_virtual_environment_file.authentik_cloud_init.id
  }

  serial_device {}

  lifecycle {
    prevent_destroy = false
    ignore_changes = [
      disk[0].import_from,
    ]
  }
}

output "authentik_vm_ip" {
  value = var.authentik_vm_ip
}

output "authentik_ssh" {
  value = "ssh ${var.authentik_vm_user}@${var.authentik_vm_ip}"
}

output "authentik_url" {
  value = "http://${var.authentik_vm_ip}:9000"
}