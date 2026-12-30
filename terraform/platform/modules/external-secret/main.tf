# Generic ExternalSecret: reads properties of one remote secret (Vault path) into a Kubernetes
# Secret, optionally rendered through a template. Optional parts of the spec are only set when
# used, so the manifest stays minimal.
locals {
  template_metadata = length(var.template_labels) > 0 ? { labels = var.template_labels } : null

  template = var.template_data == null && local.template_metadata == null ? null : merge(
    { type = var.template_type },
    { for k, v in { metadata = local.template_metadata } : k => v if v != null },
    { for k, v in { data = var.template_data } : k => v if v != null },
  )

  data = [
    for secret_key, property in var.data : {
      secretKey = secret_key
      remoteRef = {
        key      = var.remote_key
        property = property
      }
    }
  ]

  # extract_all: every property of the remote secret becomes a key of the Secret
  data_from = var.extract_all ? [{ extract = { key = var.remote_key } }] : null
}

resource "kubernetes_manifest" "external_secret" {
  manifest = {
    apiVersion = "external-secrets.io/v1"
    kind       = "ExternalSecret"
    metadata = {
      name      = var.name
      namespace = var.namespace
    }
    spec = merge(
      {
        refreshInterval = var.refresh_interval
        secretStoreRef = {
          name = var.secret_store_name
          kind = var.secret_store_kind
        }
        target = merge(
          {
            name           = coalesce(var.target_secret_name, var.name)
            creationPolicy = var.creation_policy
          },
          { for k, v in { template = local.template } : k => v if v != null },
        )
      },
      { for k, v in { data = local.data } : k => v if length(v) > 0 },
      { for k, v in { dataFrom = local.data_from } : k => v if v != null },
    )
  }
}
