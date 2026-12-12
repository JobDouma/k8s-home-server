terraform {
  required_version = ">= 1.8.0"

  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.30"
    }
    flux       = { source = "fluxcd/flux", version = "~> 1.4" }
    helm       = { source = "hashicorp/helm", version = "~> 2.12" } 
  }
}