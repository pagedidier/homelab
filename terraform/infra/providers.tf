terraform {
  # ephemeral resources and write-only attributes
  required_version = ">= 1.11"
  backend "http" {}
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.127.0"
    }
    null = {
      source  = "hashicorp/null"
      version = "3.3.2"
    }
    infomaniak = {
      source  = "Infomaniak/infomaniak"
      version = "1.4.1"
    }
    time = {
      source  = "hashicorp/time"
      version = "0.14.2"
    }
    gitlab = {
      source  = "gitlabhq/gitlab"
      version = "19.7.0"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "5.14.0"
    }
  }
}


provider "infomaniak" {
  token = local.secrets.infomaniak_token
}

provider "proxmox" {
  endpoint = local.secrets.pvc["pvc01"].proxmox_endpoint
  username = local.secrets.pvc["pvc01"].proxmox_username
  password = local.secrets.pvc["pvc01"].proxmox_password
  insecure = true
  ssh {
    agent    = true
    username = local.secrets.pvc["pvc01"].proxmox_ssh_user
  }
}

provider "gitlab" {
  token = local.secrets.gitlab_pat
}

provider "vault" {
  address = local.secrets.vault_addr
  token   = local.secrets.vault_token
}