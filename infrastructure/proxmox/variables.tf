variable "proxmox_endpoint" {
  type    = string
  default = "https://10.10.10.20:8006/"
}

variable "proxmox_api_token" {
  type      = string
  sensitive = true
}

variable "vm_datastore_id" {
  type    = string
  default = "local-lvm"
}

variable "iso_datastore_id" {
  type    = string
  default = "local"
}

variable "cluster_name" {
  type    = string
  default = "home"
}

variable "talos_version" {
  type    = string
  default = "v1.14.6"
}

variable "talos_extensions" {
  type    = list(string)
  default = ["siderolabs/qemu-guest-agent"]
}

variable "cluster_vip" {
  type    = string
  default = null
}

variable "network_gateway" {
  description = "Default gateway for Talos control-plane nodes (OPNsense LAN interface)."
  type        = string
  default     = "10.10.10.1"
}

variable "vm_revision" {
  description = "Bump this to force full recreation of every Talos VM, machine and agent step."
  type        = number
  default     = 1
}

# ── Flux bootstrap ──────────────────────────────────────────────

variable "github_token" {
  description = "GitHub PAT with repo:read+write scope for Flux bootstrap"
  type        = string
  sensitive   = true
}

variable "github_owner" {
  description = "GitHub user or organisation"
  type        = string
  default     = "JobDouma"
}

variable "github_repo" {
  description = "GitHub repository name"
  type        = string
  default     = "k8s-home-server"
}

variable "github_branch" {
  description = "Branch Flux syncs from"
  type        = string
  default     = "main"
}

variable "flux_path" {
  description = "Path inside the git repo where Flux cluster config lives"
  type        = string
  default     = "clusters/talos-home"
}

variable "flux_version" {
  description = "Flux version to install"
  type        = string
  default     = "v2.10.1"
}

# ── SOPS age key ──────────────────────────────────────────────

variable "sops_age_key_file" {
  description = "Path to the SOPS age private key file used by Flux to decrypt secrets. Supports ~ expansion."
  type        = string
  default     = "~/.config/sops/age/keys.txt"
}

# ── Authentik VM ──────────────────────────────────────────────
variable "authentik_vm_ip" {
  description = "Static IP of the Authentik VM on pve-lenovo."
  type        = string
  default     = "10.10.10.40"
}

variable "authentik_vm_user" {
  type    = string
  default = "job"
}

variable "authentik_vm_ssh_public_key" {
  description = "SSH public key injected via cloud-init."
  type        = string
}

variable "snippets_datastore_id" {
  description = "Datastore with the 'snippets' content type enabled (needed for cloud-init user-data)."
  type        = string
  default     = "local"
}

variable "authentik_vm_password" {
  description = "Plain-text password for the authentik VM user (used by cloud-init)."
  type        = string
  sensitive   = true
}

variable "authentik_secret_key" {
  type      = string
  sensitive = true
  # generate once: openssl rand -base64 48
}

variable "authentik_postgres_password" {
  type      = string
  sensitive = true
  # generate once: openssl rand -base64 24
}

variable "authentik_bootstrap_password" {
  type      = string
  sensitive = true
  default   = "" # leave empty for random password printed in logs
}

# ── Home Assistant VM ─────────────────────────────────────
variable "haos_version" {
  description = "Home Assistant OS release (e.g. '13.2'). See https://github.com/home-assistant/operating-system/releases"
  type        = string
  default     = "18.4" # ← bump to the latest stable release
}