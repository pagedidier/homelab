terraform {
  # ephemeral resources and write-only attributes
  required_version = ">= 1.11"
  backend "http" {}
  required_providers {
    gitlab = {
      source  = "gitlabhq/gitlab"
      version = "19.7.0"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "5.14.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "3.6.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
    time = {
      source  = "hashicorp/time"
      version = "0.14.2"
    }
  }
}

provider "gitlab" {
  token = local.secrets.gitlab_pat
}

provider "vault" {
  address = var.vault_addr
  token   = local.secrets.vault_token
}
provider "kubernetes" {
  config_path = "~/.kube/config"
}