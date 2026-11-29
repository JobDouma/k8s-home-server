output "vlan_ids" {
  description = "Created VLAN interface IDs"
  value = {
    mgmt   = opnsense_interfaces_vlan.mgmt.id
    iot    = opnsense_interfaces_vlan.iot.id
    home   = opnsense_interfaces_vlan.home.id
    guest  = opnsense_interfaces_vlan.guest.id
    camera = opnsense_interfaces_vlan.camera.id
  }
}

output "dhcp_subnet_ids" {
  description = "Created Kea DHCP subnet IDs"
  value = {
    mgmt   = opnsense_kea_dhcpv4_subnet.mgmt.id
    iot    = opnsense_kea_dhcpv4_subnet.iot.id
    home   = opnsense_kea_dhcpv4_subnet.home.id
    guest  = opnsense_kea_dhcpv4_subnet.guest.id
    camera = opnsense_kea_dhcpv4_subnet.camera.id
  }
}

output "firewall_rule_ids" {
  description = "Created firewall rule IDs"
  value = merge(
    { for k, v in opnsense_firewall_filter.dhcp          : "dhcp_${k}"          => v.id },
    { for k, v in opnsense_firewall_filter.block_private : "block_private_${k}" => v.id },
    { for k, v in opnsense_firewall_filter.block_dot     : "block_dot_${k}"     => v.id },
    {
      mgmt_allow_all      = opnsense_firewall_filter.mgmt_allow_all.id

      iot_dns             = opnsense_firewall_filter.iot_dns.id
      iot_ntp             = opnsense_firewall_filter.iot_ntp.id
      iot_ha              = opnsense_firewall_filter.iot_ha.id
      iot_mdns            = opnsense_firewall_filter.iot_mdns.id
      iot_internet        = opnsense_firewall_filter.iot_internet.id

      home_dns            = opnsense_firewall_filter.home_dns.id
      home_ntp            = opnsense_firewall_filter.home_ntp.id
      home_ha             = opnsense_firewall_filter.home_ha.id
      home_to_traefik     = opnsense_firewall_filter.home_to_traefik.id
      home_traefik_http   = opnsense_firewall_filter.home_traefik_http.id
      home_mdns           = opnsense_firewall_filter.home_mdns.id
      admin_to_mgmt       = opnsense_firewall_filter.admin_to_mgmt.id
      admin_icmp          = opnsense_firewall_filter.admin_icmp.id
      home_truenas_smb    = opnsense_firewall_filter.home_truenas_smb.id
      home_to_mgmt_rtsp   = opnsense_firewall_filter.home_to_mgmt_rtsp.id
      home_to_blocky_vip  = opnsense_firewall_filter.home_to_blocky_vip.id
      home_internet       = opnsense_firewall_filter.home_internet.id

      guest_dns           = opnsense_firewall_filter.guest_dns.id
      guest_ntp           = opnsense_firewall_filter.guest_ntp.id
      guest_internet      = opnsense_firewall_filter.guest_internet.id

      camera_dns          = opnsense_firewall_filter.camera_dns.id
      camera_ntp          = opnsense_firewall_filter.camera_ntp.id
      camera_nvr_rtsp     = opnsense_firewall_filter.camera_nvr_rtsp.id
      camera_ha           = opnsense_firewall_filter.camera_ha.id
      camera_default_deny = opnsense_firewall_filter.camera_default_deny.id
    }
  )
}