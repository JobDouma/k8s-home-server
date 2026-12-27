# authentik-vm.tf
# Terraform only creates the VM and bootstraps Docker.
# Authentik itself is deployed from infrastructure/authentik with docker compose.

resource "proxmox_download_file" "ubuntu_cloud_image" {
  overwrite = false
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
    data      = <<-EOT
      #cloud-config
      hostname: authentik
      manage_etc_hosts: true
      timezone: Europe/Amsterdam

      ssh_pwauth: true

      users:
        - name: ${var.authentik_vm_user}
          groups: [sudo]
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
}

resource "proxmox_virtual_environment_vm" "authentik" {
  name      = "authentik"
  vm_id     = 140
  node_name = "pve-lenovo"

  description = "Authentik VM - Docker bootstrap only. App deployment is done from infrastructure/authentik."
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
    dedicated = 8192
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
    prevent_destroy = true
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