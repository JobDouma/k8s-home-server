provider "kubernetes" {
  config_path = "${path.module}/../proxmox/kubeconfig"
}

provider "flux" {
  kubernetes = {
    config_path = "${path.module}/../proxmox/kubeconfig"
  }

  git = {
    url    = "https://github.com/${var.github_owner}/${var.github_repo}.git"
    branch = var.github_branch
    http = {
      username = "git"
      password = var.github_token
    }
  }
}

resource "kubernetes_namespace" "flux_system" {
  metadata {
    name = "flux-system"
  }
}

resource "kubernetes_secret" "sops_age" {
  depends_on = [kubernetes_namespace.flux_system]

  metadata {
    name      = "sops-age"
    namespace = "flux-system"
  }

  data = {
    "age.agekey" = file(pathexpand(var.sops_age_key_file))
  }
}

resource "flux_bootstrap_git" "this" {
  depends_on = [
    kubernetes_namespace.flux_system,
    kubernetes_secret.sops_age,
    helm_release.cilium,
  ]

  path                 = var.flux_path
  version              = var.flux_version
  network_policy       = true
  watch_all_namespaces = true
  delete_git_manifests = false

  components_extra = [
    "image-reflector-controller",
    "image-automation-controller",
  ]
}