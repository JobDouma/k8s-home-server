# ─────────────────────────────────────────────────────────────────
# Interface name assumption
# ─────────────────────────────────────────────────────────────────
#   opt1 → VLAN 10 (MGMT)
#   opt2 → VLAN 20 (IOT)
#   opt3 → VLAN 30 (HOME)
#   opt4 → VLAN 40 (GUEST)
#   opt5 → VLAN 50 (CAMERA)
#
# If you re-order them in Interfaces → Assignments you MUST update
# every reference below. See ./vlan.tf for the prevent_destroy
# rationale that keeps this ordering stable.
#
# mDNS: OPNsense does not forward multicast between interfaces. The
# *_mdns rules only permit the flow; install the `os-mdns-repeater`
# plugin and enable it on MGMT, IOT and HOME for discovery to work.
#
# Rule order (top-down, by `sequence`) on each untrusted VLAN:
#   1. specific allows (DNS, NTP, services)
#   2. block all private ranges
#   3. block DNS-over-TLS/QUIC (stops bypassing Blocky)
#   4. allow Internet
#
# DHCP rules are omitted: OPNsense adds them automatically for any
# interface that runs a DHCP server.
# ─────────────────────────────────────────────────────────────────

locals {
  egress_vlans = {
    iot   = { iface = "opt2", net = "10.10.20.0/24", seq_private = 29, seq_dot = 30 }
    home  = { iface = "opt3", net = "10.10.30.0/24", seq_private = 53, seq_dot = 54 }
    guest = { iface = "opt4", net = "10.10.40.0/24", seq_private = 69, seq_dot = 70 }
  }
}

# ── Aliases ──────────────────────────────────────────────────────

resource "opnsense_firewall_alias" "private_nets" {
  name        = "private_nets"
  type        = "network"
  content     = ["10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"]
  description = "RFC1918"
}

resource "opnsense_firewall_alias" "admin_hosts" {
  name        = "admin_hosts"
  type        = "host"
  content     = ["10.10.30.50", "10.10.30.51", "10.10.30.52", "10.10.30.54"]
  description = "HOME devices allowed to manage MGMT (desktop, phone, laptop)"
}

resource "opnsense_firewall_alias" "admin_ports" {
  name        = "admin_ports"
  type        = "port"
  content     = ["22", "80", "443", "8006", "6443", "50000"]
  description = "SSH, HTTP, HTTPS, Proxmox, Kube, Talos"
}

resource "opnsense_firewall_alias" "dot_port" {
  name        = "dot_port"
  type        = "port"
  content     = ["53", "853"]
  description = "DNS over TLS / QUIC"
}

# ── Shared rules for IOT / HOME / GUEST ──────────────────────────

# One private-range block per untrusted VLAN
resource "opnsense_firewall_filter" "block_private" {
  for_each    = local.egress_vlans
  description = "${upper(each.key)}: block all private ranges"
  interface   = { interface = [each.value.iface] }
  filter = {
    action      = "block"
    direction   = "in"
    protocol    = "any"
    source      = { net = each.value.net }
    destination = { net = opnsense_firewall_alias.private_nets.name }
  }
  sequence = each.value.seq_private
}

# Stop DoT/DoQ from bypassing Blocky (DoH cannot be blocked this way)
resource "opnsense_firewall_filter" "block_dot" {
  for_each    = local.egress_vlans
  description = "${upper(each.key)}: block external DNS, DoT, DoQ"
  interface   = { interface = [each.value.iface] }
  filter = {
    action      = "block"
    direction   = "in"
    protocol    = "TCP/UDP"
    source      = { net = each.value.net }
    destination = { net = "any", port = opnsense_firewall_alias.dot_port.name }
  }
  sequence = each.value.seq_dot
}

# ── MGMT VLAN (opt1) ─────────────────────────────────────────────
# Trusted network: allow all outbound and internal.

resource "opnsense_firewall_filter" "mgmt_allow_all" {
  description = "MGMT: allow all traffic"
  interface   = { interface = ["opt1"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "any"
    source      = { net = "10.10.10.0/24" }
    destination = { net = "any" }
  }
  sequence = 10
}

# ── IOT VLAN (opt2) ──────────────────────────────────────────────

resource "opnsense_firewall_filter" "iot_dns" {
  description = "IOT: allow DNS to Blocky"
  interface   = { interface = ["opt2"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP/UDP"
    source      = { net = "10.10.20.0/24" }
    destination = { net = "10.10.10.53", port = "53" }
  }
  sequence = 20
}

resource "opnsense_firewall_filter" "iot_ntp" {
  description = "IOT: allow NTP to OPNsense"
  interface   = { interface = ["opt2"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "UDP"
    source      = { net = "10.10.20.0/24" }
    destination = { net = "10.10.20.1", port = "123" }
  }
  sequence = 21
}

resource "opnsense_firewall_filter" "iot_ha" {
  description = "IOT: allow Home Assistant"
  interface   = { interface = ["opt2"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP"
    source      = { net = "10.10.20.0/24" }
    destination = { net = var.home_assistant_ip, port = "8123" }
  }
  sequence = 22
}

resource "opnsense_firewall_filter" "iot_mdns" {
  description = "IOT: allow mDNS discovery (requires os-mdns-repeater)"
  interface   = { interface = ["opt2"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "UDP"
    source      = { net = "10.10.20.0/24" }
    destination = { net = "224.0.0.251", port = "5353" }
  }
  sequence = 23
}

resource "opnsense_firewall_filter" "iot_internet" {
  description = "IOT: allow Internet access"
  interface   = { interface = ["opt2"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "any"
    source      = { net = "10.10.20.0/24" }
    destination = { net = "any" }
  }
  sequence = 32
}

# ── HOME VLAN (opt3) ─────────────────────────────────────────────

resource "opnsense_firewall_filter" "home_dns" {
  description = "HOME: allow DNS to OPNsense"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP/UDP"
    source      = { net = "10.10.30.0/24" }
    destination = { net = "10.10.30.1", port = "53" }
  }
  sequence = 40
}

resource "opnsense_firewall_filter" "home_ntp" {
  description = "HOME: allow NTP to OPNsense"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "UDP"
    source      = { net = "10.10.30.0/24" }
    destination = { net = "10.10.30.1", port = "123" }
  }
  sequence = 41
}

resource "opnsense_firewall_filter" "home_ha" {
  description = "HOME: allow Home Assistant UI"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP"
    source      = { net = "10.10.30.0/24" }
    destination = { net = var.home_assistant_ip, port = "8123" }
  }
  sequence = 42
}

resource "opnsense_firewall_filter" "home_to_traefik" {
  description = "HOME: allow Traefik VIP (all .lan apps)"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP"
    source      = { net = "10.10.30.0/24" }
    destination = { net = "10.10.10.100", port = "443" }
  }
  sequence = 43
}

resource "opnsense_firewall_filter" "home_traefik_http" {
  description = "HOME: allow Traefik VIP HTTP (redirect to HTTPS)"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP"
    source      = { net = "10.10.30.0/24" }
    destination = { net = "10.10.10.100", port = "80" }
  }
  sequence = 44
}

resource "opnsense_firewall_filter" "home_mdns" {
  description = "HOME: allow mDNS discovery (requires os-mdns-repeater)"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "UDP"
    source      = { net = "10.10.30.0/24" }
    destination = { net = "224.0.0.251", port = "5353" }
  }
  sequence = 45
}

resource "opnsense_firewall_filter" "admin_to_mgmt" {
  description = "HOME admins: SSH/HTTP/HTTPS/Proxmox to MGMT"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP"
    source      = { net = opnsense_firewall_alias.admin_hosts.name }
    destination = { net = "10.10.10.0/24", port = opnsense_firewall_alias.admin_ports.name }
  }
  sequence = 46
}

resource "opnsense_firewall_filter" "admin_icmp" {
  description = "HOME admins: ICMP to MGMT"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "ICMP"
    source      = { net = opnsense_firewall_alias.admin_hosts.name }
    destination = { net = "10.10.10.0/24" }
  }
  sequence = 47
}

resource "opnsense_firewall_filter" "home_truenas_smb" {
  description = "HOME: allow TrueNAS SMB"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP"
    source      = { net = "10.10.30.0/24" }
    destination = { net = "10.10.10.10", port = "445" }
  }
  sequence = 48
}

resource "opnsense_firewall_filter" "home_to_mgmt_rtsp" {
  description = "HOME: allow RTSP to NVR for stream viewing"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP"
    source      = { net = "10.10.30.0/24" }
    destination = { net = var.nvr_ip, port = "554" }
  }
  sequence = 49
}

resource "opnsense_firewall_filter" "home_to_blocky_vip" {
  description = "HOME: allow DNS to Blocky VIP (hardcoded clients)"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP/UDP"
    source      = { net = "10.10.30.0/24" }
    destination = { net = "10.10.10.53", port = "53" }
  }
  sequence = 50
}

resource "opnsense_firewall_filter" "tv_jellyfin" {
  description = "TV: allow Jellyfin HTTP"
  interface   = { interface = ["opt3"] } # IoT: opt2
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP"
    source      = { net = "10.10.30.53/32" } # TV's IP
    destination = { net = "10.10.10.210", port = "8096" }
  }
  sequence = 51 # IoT: 24
}

resource "opnsense_firewall_filter" "home_internet" {
  description = "HOME: allow Internet access"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "any"
    source      = { net = "10.10.30.0/24" }
    destination = { net = "any" }
  }
  sequence = 56
}

# ── GUEST VLAN (opt4) ────────────────────────────────────────────
# DNS/NTP to the gateway, then Internet only.

resource "opnsense_firewall_filter" "guest_dns" {
  description = "GUEST: allow DNS to Blocky"
  interface   = { interface = ["opt4"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP/UDP"
    source      = { net = "10.10.40.0/24" }
    destination = { net = "10.10.10.53", port = "53" }
  }
  sequence = 60
}

resource "opnsense_firewall_filter" "guest_ntp" {
  description = "GUEST: allow NTP to OPNsense"
  interface   = { interface = ["opt4"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "UDP"
    source      = { net = "10.10.40.0/24" }
    destination = { net = "10.10.40.1", port = "123" }
  }
  sequence = 61
}

resource "opnsense_firewall_filter" "guest_internet" {
  description = "GUEST: allow Internet only"
  interface   = { interface = ["opt4"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "any"
    source      = { net = "10.10.40.0/24" }
    destination = { net = "any" }
  }
  sequence = 72
}

# ── CAMERA VLAN (opt5) ───────────────────────────────────────────
# DNS, NTP, RTSP to NVR, HA UI, then default deny (internal + WAN).
# If cameras need cloud or OTA access, add a specific allow below
# sequence 89. Do NOT remove the default deny.

resource "opnsense_firewall_filter" "camera_dns" {
  description = "CAMERA: allow DNS to Blocky"
  interface   = { interface = ["opt5"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP/UDP"
    source      = { net = "10.10.50.0/24" }
    destination = { net = "10.10.10.53", port = "53" }
  }
  sequence = 80
}

resource "opnsense_firewall_filter" "camera_ntp" {
  description = "CAMERA: allow NTP to OPNsense"
  interface   = { interface = ["opt5"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "UDP"
    source      = { net = "10.10.50.0/24" }
    destination = { net = "10.10.50.1", port = "123" }
  }
  sequence = 81
}

resource "opnsense_firewall_filter" "camera_nvr_rtsp" {
  description = "CAMERA: allow RTSP to NVR"
  interface   = { interface = ["opt5"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP"
    source      = { net = "10.10.50.0/24" }
    destination = { net = var.nvr_ip, port = "554" }
  }
  sequence = 82
}

resource "opnsense_firewall_filter" "camera_ha" {
  description = "CAMERA: allow Home Assistant UI"
  interface   = { interface = ["opt5"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP"
    source      = { net = "10.10.50.0/24" }
    destination = { net = var.home_assistant_ip, port = "8123" }
  }
  sequence = 83
}

resource "opnsense_firewall_filter" "camera_default_deny" {
  description = "CAMERA: default deny (internal + WAN)"
  interface   = { interface = ["opt5"] }
  filter = {
    action      = "block"
    direction   = "in"
    protocol    = "any"
    source      = { net = "10.10.50.0/24" }
    destination = { net = "any" }
  }
  sequence = 89
}
resource "opnsense_firewall_filter" "dhcp" {
  for_each = {
    iot    = { iface = "opt2", gw = "10.10.20.1", seq = 19 }
    home   = { iface = "opt3", gw = "10.10.30.1", seq = 39 }
    guest  = { iface = "opt4", gw = "10.10.40.1", seq = 59 }
    camera = { iface = "opt5", gw = "10.10.50.1", seq = 79 }
  }
  description = "${upper(each.key)}: allow DHCP to OPNsense"
  interface   = { interface = [each.value.iface] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "UDP"
    source      = { net = "any", port = "68" }
    destination = { net = each.value.gw, port = "67" }
  }
  sequence = each.value.seq
}

resource "opnsense_firewall_filter" "home_truenas_nfs" {
  description = "HOME: allow TrueNAS NFS"
  interface   = { interface = ["opt3"] }
  filter = {
    action      = "pass"
    direction   = "in"
    protocol    = "TCP"
    source      = { net = "10.10.30.0/24" }
    destination = { net = "10.10.10.10", port = "2049" }
  }
  sequence = 52
}
