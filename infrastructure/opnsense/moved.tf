moved {
  from = opnsense_firewall_filter.iot_dhcp
  to   = opnsense_firewall_filter.dhcp["iot"]
}
moved {
  from = opnsense_firewall_filter.home_dhcp
  to   = opnsense_firewall_filter.dhcp["home"]
}
moved {
  from = opnsense_firewall_filter.guest_dhcp
  to   = opnsense_firewall_filter.dhcp["guest"]
}
moved {
  from = opnsense_firewall_filter.camera_dhcp
  to   = opnsense_firewall_filter.dhcp["camera"]
}
