# Central recreate trigger. Bump var.vm_revision (e.g. 1 -> 2) to wipe
# every Talos VM + machine + agent setup on the next apply.
resource "terraform_data" "vm_revision" {
  input = var.vm_revision
}

resource "proxmox_virtual_environment_vm" "talos" {
  for_each = local.talos_nodes

  name      = each.key
  vm_id     = each.value.vm_id
  node_name = each.value.proxmox_node

  description = "Talos control plane (${each.value.vlan_id != null ? "VLAN ${each.value.vlan_id}" : "untagged"}), managed by OpenTofu"
  tags        = ["talos", "control-plane", "kubernetes", "terraform"]

  machine    = "q35"
  bios       = "seabios"
  boot_order = ["scsi0", "ide2"]

  started         = true
  stop_on_destroy = true

  agent {
    enabled = false
    timeout = "2m" # fail fast; the warning is non-fatal
    wait_for_ip {
      disabled = true # skip the guest-agent IP poll entirely
    }
  }
  cpu {
    cores = 4
    type  = "x86-64-v2-AES"
  }

  memory {
    dedicated = each.value.memory
  }

  disk {
    datastore_id = var.vm_datastore_id
    interface    = "scsi0"
    size         = 100
    iothread     = true
    discard      = "on"
    file_format  = "raw"
  }

  # Longhorn dedicated data disk
  disk {
    datastore_id = var.vm_datastore_id
    interface    = "scsi1"
    size         = 50
    iothread     = true
    discard      = "on"
    file_format  = "raw"
  }

  cdrom {
    file_id   = local.talos_iso_file_ids[each.value.proxmox_node]
    interface = "ide2"
  }

  network_device {
    bridge      = local.proxmox_nodes[each.value.proxmox_node].bridge_name
    model       = "virtio"
    vlan_id     = each.value.vlan_id
    mac_address = each.value.mac
  }

  serial_device {}

  depends_on = [
    proxmox_download_file.talos_iso,
  ]

  lifecycle {
    prevent_destroy      = true
    replace_triggered_by = [terraform_data.vm_revision]
    ignore_changes       = [agent[0].enabled]
  }
}