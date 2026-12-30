data "gitlab_project" "homelab" {
  id = 54910045
}

resource "gitlab_project_deploy_token" "argocd_k3s_prod" {
  project = data.gitlab_project.homelab.id
  name    = "Read token for argocd k3s prod"
  scopes  = ["read_repository"]
}

# Argo CD admin password. Argo CD reads a bcrypt hash (argocd-secret admin.password), merged into
# the chart's argocd-secret by an ExternalSecret (terraform/platform, module argocd/admin-secret).
# Taint random_password.argocd_admin to rotate it.
resource "random_password" "argocd_admin" {
  length           = 32
  override_special = "-_.+="
}

# admin.passwordMtime: Argo CD invalidates the admin sessions issued before it
resource "time_static" "argocd_admin_password" {
  triggers = {
    password = random_password.argocd_admin.bcrypt_hash
  }
}

resource "vault_kv_secret_v2" "argocd_k3s_prod" {
  mount = vault_mount.argocd.id
  name  = "argocd.twop.ch"

  data_json = jsonencode({
    "token" : gitlab_project_deploy_token.argocd_k3s_prod.token,
    "username" : gitlab_project_deploy_token.argocd_k3s_prod.username
    "admin_password" : random_password.argocd_admin.result
    "admin_password_bcrypt" : random_password.argocd_admin.bcrypt_hash
    "admin_password_mtime" : time_static.argocd_admin_password.rfc3339
  })
}