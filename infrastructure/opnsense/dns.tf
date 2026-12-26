# ─────────────────────────────────────────────────────────────────
# DNS host overrides (Unbound on OPNsense)
# ─────────────────────────────────────────────────────────────────
# Every VLAN's DHCP hands out its OPNsense gateway as resolver, so
# Unbound must know every .lan name. Resolution order:
#   1. Specific records below (infra devices, VIPs)
#   2. Wildcard *.lan -> Traefik (all web apps: jellyfin, immich, ...)
#
# New web app behind Traefik: no change needed here.
# New non-Traefik device:     add one line to local.lan_hosts.
#
# VIPs come from Cilium LB-IPAM (see infrastructure/cilium/config).
# ─────────────────────────────────────────────────────────────────

locals {
  # hostname => { ip, description }
  lan_hosts = {
    ha       = { ip = "10.10.10.15", description = "Home Assistant" }
    tplink   = { ip = "10.10.10.7", description = "TP-Link TL-SG108PE" }
    # ── VIPs ──────────────────────────────────────────────────
    dns     = { ip = "10.10.10.53",  description = "Blocky DNS VIP (Cilium LB-IPAM)" }
    traefik = { ip = "10.10.10.100", description = "Traefik ingress VIP (Cilium LB-IPAM)" }

    # ── Network gear ──────────────────────────────────────────
    opnsense = { ip = "10.10.10.1", description = "OPNsense (MGMT gateway)" }
    switch   = { ip = "10.10.10.3", description = "Horaco core switch" }
    omada    = { ip = "10.10.10.6", description = "Omada EAP770" } # dhcp.tf says .6, align one of them

    # ── Servers ───────────────────────────────────────────────
    truenas = { ip = "10.10.10.10", description = "TrueNAS" }
    # rpi     = { ip = "10.10.10.12", description = "Raspberry Pi" }

    # ── Proxmox hosts ─────────────────────────────────────────
    pve-topton = { ip = "10.10.10.20", description = "Proxmox Topton" }
    pve-hp1    = { ip = "10.10.10.22", description = "Proxmox HP ProDesk 1" }
    pve-lenovo = { ip = "10.10.10.21", description = "Proxmox Lenovo" }

    # ── Talos nodes ───────────────────────────────────────────
    cp-topton   = { ip = "10.10.10.30", description = "Talos control plane" }
    cp-lenovo   = { ip = "10.10.10.31", description = "Talos worker (Lenovo)" }
    cp-hp1      = { ip = "10.10.10.32", description = "Talos worker (HP ProDesk 1)" }
  }
}

resource "opnsense_unbound_host_override" "lan" {
  for_each    = local.lan_hosts
  enabled     = true
  description = each.value.description
  hostname    = each.key
  domain      = "lan"
  type        = "A"
  server      = each.value.ip
}

# Catch-all: every other *.lan name is a web app behind Traefik.
resource "opnsense_unbound_host_override" "app" {
  for_each = toset(["auth", "longhorn", "blocky", "cilium", "dashy", "freshrss", "immich", "jellyfin",
    "jellyseerr", "joplin", "prowlarr", "qbittorrent", "radarr", "sonarr"])
  enabled     = true
  description = "${each.key} via Traefik"
  hostname    = each.key
  domain      = "lan"
  type        = "A"
  server      = "10.10.10.100"
}
