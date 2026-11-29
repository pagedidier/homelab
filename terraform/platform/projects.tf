module "timer" {
  source            = "./modules/project"
  gitlab_project_id = 57345278
  registry_server   = var.registry_server
  domain_name       = var.domain_name
  project_name      = "timer"
}

module "bidoo" {
  source            = "./modules/project"
  gitlab_project_id = 89480709
  registry_server   = var.registry_server
  domain_name       = var.domain_name
  project_name      = "bidoo"
}



module "timer-dev-argocd" {
  source = "./modules/argocd/application-helm"

  application_name = "timer"
  environment      = "dev"
}

module "navan" {
  source            = "./modules/project"
  gitlab_project_id = 61487434
  registry_server   = var.registry_server
  domain_name       = var.domain_name
  project_name      = "navan"
}

module "navan-api" {
  source            = "./modules/project"
  gitlab_project_id = 71696511
  registry_server   = var.registry_server
  domain_name       = var.domain_name
  project_name      = "navan-api"
}


module "todo" {
  source            = "./modules/project"
  gitlab_project_id = 40519341
  registry_server   = var.registry_server
  domain_name       = var.domain_name
  project_name      = "todo"
}

module "auth" {
  source            = "./modules/project"
  gitlab_project_id = 40847160
  registry_server   = var.registry_server
  domain_name       = var.domain_name
  project_name      = "auth"
}

module "autodel" {
  source            = "./modules/project"
  gitlab_project_id = 77042100
  registry_server   = var.registry_server
  domain_name       = var.domain_name
  project_name      = "autodel"
}

module "cheap" {
  source            = "./modules/project"
  gitlab_project_id = 84247629
  registry_server   = var.registry_server
  domain_name       = var.domain_name
  project_name      = "cheap"
}

module "autodel-argocd" {
  source = "./modules/argocd/application-helm"

  application_name = "autodel"
  environment      = "prod"
}

module "uptimekuma-argocd" {
  source = "./modules/argocd/application-manifests"

  application_name = "uptimekuma"
}


module "audiobookshelf-argocd" {
  source = "./modules/argocd/application-manifests"

  application_name = "audiobookshelf"
}

module "nextcloud-argocd" {
  source = "./modules/argocd/application-manifests"

  application_name = "nextcloud"
}

module "cheap-argocd" {
  source = "./modules/argocd/application-helm"

  application_name = "cheap"
  environment      = "prod"
}


module "bidoo-argocd" {
  source = "./modules/argocd/application-helm"

  application_name = "bidoo"
  environment      = "prod"
}

module "cheap_previews" {
  source = "./modules/argocd/applicationset-manifests"

  application_name = "cheap-preview"
  gitlab_project   = "two-p/cheap"

  helm_config = {
    releaseName = "cheap-mr-{{number}}"
    valuesObject = {
      api = {
        revisionHistoryLimit = 0
      }
      worker = {
        revisionHistoryLimit = 0
      }
      webapp = {
        revisionHistoryLimit = 0
      }
      mysql = {
        enabled = true
      }
      version       = "mr-{{number}}-{{head_short_sha}}"
      domain        = "cheap.twop.ch"
      previewPrefix = "mr-{{number}}"
      environment   = "preview"
      entrypoint    = "web-private"
    }
  }
}
