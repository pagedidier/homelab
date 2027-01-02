resource "helm_release" "headlamp" {
  name       = "headlamp"
  repository = "https://kubernetes-sigs.github.io/headlamp/"
  chart      = "headlamp"

  namespace        = "headlamp"
  create_namespace = true
}

resource "kubernetes_service_account_v1" "admin_user_headlamp" {
  metadata {
    name      = "admin-user"
    namespace = "headlamp"
  }
  depends_on = [helm_release.headlamp]
}


resource "kubernetes_cluster_role_binding_v1" "admin_user" {
  metadata {
    name = "admin-user"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "cluster-admin"
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account_v1.admin_user_headlamp.metadata[0].name
    namespace = kubernetes_service_account_v1.admin_user_headlamp.metadata[0].namespace
  }
}

resource "helm_release" "vault" {
  name             = "vault"
  repository       = "https://helm.releases.hashicorp.com"
  chart            = "vault"
  namespace        = "vault"
  create_namespace = true

  set = [{
    name  = "global.externalVaultAddr"
    value = "https://vault.twop.ch"
  }]
}

resource "kubernetes_secret_v1" "vault_token" {
  metadata {
    name      = "vault-token-g955r"
    namespace = "vault"
    annotations = {
      "kubernetes.io/service-account.name" = "vault"
    }
  }

  type = "kubernetes.io/service-account-token"
}

resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  # Pinned so an apply doesn't upgrade Argo CD to the latest chart
  version          = "10.9.2"
  namespace        = "argocd"
  create_namespace = true

  force_update = true

  values = [
    file("${path.module}/values/argocd-values.yaml")
  ]
}

resource "helm_release" "external_secrets" {
  name       = "external-secrets"
  repository = "https://charts.external-secrets.io"
  chart      = "external-secrets"

  namespace        = "external-secrets"
  create_namespace = true
}

module "k3s_prod_external_infra_cluster_store" {
  source         = "./modules/external-secrets"
  role_id        = "0459aa97-0bdb-88b6-6c92-f1751c964714"
  vault_addr     = "https://vault.infra.twop.ch"
  vault_k8s_name = "k3s_prod"
}

module "k3s_prod_argo_homelab_repository" {
  source = "./modules/external-secret"

  name               = "homelab-repository-es"
  namespace          = "argocd"
  target_secret_name = "homelab-repository"
  remote_key         = "argocd/argocd.twop.ch"
  data = {
    token    = "token"
    username = "username"
  }
  template_labels = {
    "argocd.argoproj.io/secret-type" = "repository"
  }
  template_data = {
    type     = "git"
    url      = "https://gitlab.com/two-p/infrastructure/homelab.git"
    password = "{{ .token }}"
    username = "{{ .username }}"
  }
}

# Merged into the argocd-secret created by the Argo CD chart (keeps server.secretkey). Argo CD reads
# a bcrypt hash; the password itself is in the same Vault secret (terraform/vault/infra/argocd.tf)
module "k3s_prod_argo_admin_password" {
  source = "./modules/external-secret"

  name               = "argocd-admin-password-es"
  namespace          = "argocd"
  target_secret_name = "argocd-secret"
  creation_policy    = "Merge"
  remote_key         = "argocd/argocd.twop.ch"
  data = {
    "admin.password"      = "admin_password_bcrypt"
    "admin.passwordMtime" = "admin_password_mtime"
  }
}

# Mounted by the Prometheus sidecar, Store Gateway and Compactor
resource "kubernetes_secret_v1" "thanos_objstore" {
  metadata {
    name      = "thanos-objstore"
    namespace = "monitoring"
  }

  data = {
    "objstore.yml" = yamlencode({
      type = "S3"
      config = {
        bucket     = aws_s3_bucket.thanos.bucket
        endpoint   = "sos-${local.sos_zone}.exo.io"
        region     = local.sos_zone
        access_key = exoscale_iam_api_key.thanos.key
        secret_key = exoscale_iam_api_key.thanos.secret
      }
    })
  }

  type = "Opaque"
}
