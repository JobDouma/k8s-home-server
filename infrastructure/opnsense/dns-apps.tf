resource "opnsense_unbound_host_override" "app" {
  for_each = toset(["auth", "blocky", "cilium", "dashy", "freshrss", "immich", "jellyfin",
    "jellyseerr", "joplin", "prowlarr", "qbittorrent", "radarr", "sonarr"])
  enabled     = true
  description = "${each.key} via Traefik"
  hostname    = each.key
  domain      = "lan"
  type        = "A"
  server      = "10.10.10.100"
}
