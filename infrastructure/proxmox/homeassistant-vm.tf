# homeassistant-vm.tf
# Home Assistant OS (HAOS) VM on pve-lenovo.
# HAOS is the recommended deployment for Home Assistant in a VM.
# Image is distributed as .qcow2.xz so it must be decompressed before import.

locals {
  haos_image_url = "https://github.com/home-assistant/operating-system/releases/download/${var.haos_version}/haos_ova-${var.haos_version}.qcow2.xz"
  haos_cache_dir = "${path.module}/.cache"
  haos_qcow2     = "${local.haos_cache_dir}/haos_ova-${var.haos_version}.qcow2"
}

# Download + decompress the HAOS qcow2 on the machine running Terraform.
# Proxmox's import endpoint cannot read .xz archives directly.
resource "terraform_data" "haos_image_fetch" {
  triggers_replace = [var.haos_version]

  provisioner "local-exec" {
    interpreter = ["/bin/bash", "-c"]
    command     = <<-EOT
      set -eu
      mkdir -p "${local.haos_cache_dir}"
      if [ ! -f "${local.haos_qcow2}" ]; then
        curl -fsSL -o "${local.haos_qcow2}.xz" "${local.haos_image_url}"
        xz -d -f "${local.haos_qcow2}.xz"
      fi
    EOT
  }
}

resource "proxmox_virtual_environment_file" "haos_image" {
  content_type = "import"
  datastore_id = var.iso_datastore_id
  node_name    = "pve-lenovo"

  source_file {
    path      = local.haos_qcow2
    file_name = "haos_ova-${var.haos_version}.qcow2"
  }

  depends_on = [terraform_data.haos_image_fetch]
}

resource "proxmox_virtual_environment_vm" "homeassistant" {
  name      = "homeassistant"
  vm_id     = 150
  node_name = "pve-lenovo"

  description = "Home Assistant OS — managed by OpenTofu. Update via HA OTA, not Terraform."
  tags        = ["homeassistant", "haos", "terraform"]

  machine    = "q35"
  bios       = "ovmf"
  boot_order = ["scsi0"]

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
    type  = "host"
  }

  memory {
    dedicated = 4096
  }

  efi_disk {
    datastore_id = var.vm_datastore_id
    type         = "4m"
  }

  disk {
    datastore_id = var.vm_datastore_id
    interface    = "scsi0"
    import_from  = proxmox_virtual_environment_file.haos_image.id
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

  serial_device {}

  lifecycle {
    prevent_destroy = true
    ignore_changes = [
      disk[0].import_from, # HAOS updates itself OTA; don't re-import on version bump
    ]
  }
}

output "homeassistant_vm_id" {
  value = proxmox_virtual_environment_vm.homeassistant.vm_id
}

output "homeassistant_url" {
  value = "http://homeassistant.local:8123  (or http://<dhcp-ip>:8123)"
}