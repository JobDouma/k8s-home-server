# Home network

Code: `infrastructure/opnsense/`, `infrastructure/horaco-switch/config/`, `apps/blocky/`

## VLANs (10.10.<VLAN>.0/24, gateway .1)

| VLAN | Name | Use |
|---|---|---|
| 10 | MGMT | Infrastructure |
| 20 | IOT | IoT devices |
| 30 | HOME | Personal devices |
| 40 | GUEST | Internet only |
| 50 | CAMERA | Cameras, NVR |

## Addresses (10.10.10.x)

| IP | Host |
|---|---|
| .1 | OPNsense |
| .3 | Horaco switch |
| .6 | EAP770 AP |
| .7 | TL-SG108PE |
| .10 | TrueNAS |
| .15 | Home Assistant, port 80 (VM 150 on pve-lenovo) |
| .20 / .21 / .22 | pve-topton / pve-lenovo / pve-hp1 |
| .30 / .31 / .32 | Talos cp-topton / cp-lenovo / cp-hp1 |
| .53 | Blocky |
| .100 | Traefik |

## DNS

- HOME, IOT, GUEST, CAMERA use Blocky, which forwards `.lan` to OPNsense.
- MGMT uses OPNsense, so it doesn't depend on the cluster.
- Add `.lan` names in `infrastructure/opnsense/dns.tf` only.
- IOT, HOME and GUEST can't use other DNS servers (ports 53 and 853).

## Admin access from HOME

- Hosts: `.30.50` desktop, `.30.51` phone, `.30.52` laptop Wi-Fi, `.30.54` laptop wired
- TCP ports to MGMT: 22, 80, 443, 8006, 6443, 50000 (plus ping)

## Switch ports

| Port | Use |
|---|---|
| te1 | Trunk to OPNsense |
| mgi1 | AP: MGMT untagged, 20/30/40 tagged |
| mgi2-3 | TrueNAS LAG (MGMT) |
| mgi4-8 | MGMT (keep one free as fallback) |
| mgi9-24 | HOME |

## AP (manual, not in Git): https://10.10.10.6

- IP by DHCP reservation
- Home SSID (all bands): VLAN 30
- **Management > Web Server > Layer-3 Accessibility: on**
- Management VLAN: off

## Apply changes

```bash
# OPNsense
cd infrastructure/opnsense && tofu apply

# Switch (dry run by default)
cd infrastructure/horaco-switch/config
S='sudo --preserve-env=TF_VAR_switch_password tofu apply'
$S -var dry_run=false
$S -var dry_run=false -var save_after_verify=true
```

## Troubleshooting

- Stale `.lan` answer: `k exec -n dns deploy/redis-blocky -- redis-cli flushall`, then `k rollout restart deploy/blocky -n dns`
- Device reachable from MGMT but not HOME: check its gateway and its own access settings

## To do

- IoT SSID on VLAN 20 (2.4 GHz), then reconnect IoT devices
- Check CI: pushes to `main` bypass 2 required checks