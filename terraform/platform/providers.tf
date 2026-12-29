terraform {
  # ephemeral resources and write-only attributes
  required_version = ">= 1.11"
  backend "http" {}
  required_providers {
    gitlab = {
      source  = "gitlabhq/gitlab"
      version = "19.7.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "3.6.0"
    }
    docker = {
      source  = "kreuzwerker/docker"
      version = "4.7.0"
    }
    mysql = {
      source  = "petoju/mysql"
      version = "~> 3.0.72"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "5.14.0"
    }
    infomaniak = {
      source  = "Infomaniak/infomaniak"
      version = "1.4.1"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "3.3.0"
    }
    uptimekuma = {
      source  = "breml/uptimekuma"
      version = "0.8.0"
    }
    exoscale = {
      source  = "exoscale/exoscale"
      version = "0.79.1"
    }
    # Only used to manage Exoscale SOS buckets, the exoscale provider has no bucket resource
    aws = {
      source  = "hashicorp/aws"
      version = "6.75.0"
    }
  }
}

provider "exoscale" {
  key    = local.secrets.exoscale_api_key
  secret = local.secrets.exoscale_api_secret
}

provider "aws" {
  access_key = local.secrets.exoscale_api_key
  secret_key = local.secrets.exoscale_api_secret
  region     = local.sos_zone

  endpoints {
    s3 = "https://sos-${local.sos_zone}.exo.io"
  }

  skip_credentials_validation = true
  skip_region_validation      = true
  skip_requesting_account_id  = true
  skip_metadata_api_check     = true
}

provider "infomaniak" {
  token = local.secrets.infomaniak_token
}

provider "mysql" {
  endpoint = local.secrets.database["database.prod"].endpoint
  username = local.secrets.database["database.prod"].username
  password = local.secrets.database["database.prod"].password
}

provider "gitlab" {
  token = local.secrets.gitlab_pat
}

provider "docker" {
  host     = "ssh://ubuntu@192.168.0.111"
  ssh_opts = ["-o", "StrictHostKeyChecking=no", "-o", "UserKnownHostsFile=/dev/null"]
}

provider "kubernetes" {
  config_path = "~/.kube/config"
}

provider "kubernetes" {
  config_path = "~/.kube/k3s.dev.twop.ch"
  alias       = "k3s_dev"
}
provider "helm" {
  kubernetes = {
    config_path = "~/.kube/config"
  }
}

provider "helm" {
  kubernetes = {
    config_path = "~/.kube/k3s.dev.twop.ch"
  }
  alias = "k3s_dev"
}

provider "vault" {
  address = local.secrets.vault_addr
  token   = local.secrets.vault_token
}

provider "uptimekuma" {
  endpoint = local.secrets.uptimekuma_addr
  username = local.secrets.uptimekuma_username
  password = local.secrets.uptimekuma_password
}