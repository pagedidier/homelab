variable "name" {
  description = "Name of the ExternalSecret resource."
  type        = string
}

variable "namespace" {
  description = "Namespace where the ExternalSecret and target Kubernetes secret will be created."
  type        = string
}

variable "refresh_interval" {
  description = "The interval at which the ExternalSecret should refresh."
  type        = string
  default     = "1m"
}

variable "secret_store_name" {
  description = "Name of the SecretStore or ClusterSecretStore."
  type        = string
  default     = "vault-infra-backend"
}

variable "secret_store_kind" {
  description = "Kind of the SecretStore (e.g., SecretStore or ClusterSecretStore)."
  type        = string
  default     = "ClusterSecretStore"
}

variable "target_secret_name" {
  description = "Name of the resulting Kubernetes Secret. Defaults to the ExternalSecret name."
  type        = string
  default     = null
}

variable "creation_policy" {
  description = "Owner (create and own the Secret), Merge (add keys to an existing Secret), Orphan or None."
  type        = string
  default     = "Owner"

  validation {
    condition     = contains(["Owner", "Merge", "Orphan", "None"], var.creation_policy)
    error_message = "creation_policy must be Owner, Merge, Orphan or None."
  }
}

variable "remote_key" {
  description = "Path of the remote secret, e.g. argocd/argocd.twop.ch (mount/name in Vault)."
  type        = string
}

variable "data" {
  description = "Keys of the Kubernetes Secret (or template variables) => property of the remote secret."
  type        = map(string)
  default     = {}
}

variable "extract_all" {
  description = "Copy every property of the remote secret as a key of the Kubernetes Secret (dataFrom.extract)."
  type        = bool
  default     = false
}

variable "template_type" {
  description = "Type of the Kubernetes Secret, used when a template is rendered."
  type        = string
  default     = "Opaque"
}

variable "template_data" {
  description = "Templated keys of the Kubernetes Secret, e.g. { password = \"{{ .token }}\" }. null: no template, the data keys are copied as is."
  type        = map(string)
  default     = null
}

variable "template_labels" {
  description = "Labels of the Kubernetes Secret (renders a template)."
  type        = map(string)
  default     = {}
}
