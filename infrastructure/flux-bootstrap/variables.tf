variable "github_token" {
  type      = string
  sensitive = true
}

variable "github_owner" {
  type    = string
  default = "JobDouma"
}

variable "github_repo" {
  type    = string
  default = "k8s-home-server"
}

variable "github_branch" {
  type    = string
  default = "main"
}

variable "flux_path" {
  type    = string
  default = "clusters/talos-home"
}

variable "flux_version" {
  type    = string
  default = "v2.10.1"
}

variable "sops_age_key_file" {
  type    = string
  default = "~/.config/sops/age/keys.txt"
}