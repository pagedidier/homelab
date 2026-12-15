variable "init_user_password" {
  type    = string
  default = ""
}

variable "init_user_username" {
  type    = string
  default = ""
}

variable "init_ssh_keys" {
  type = list(string)
}

variable "infomaniak_token" {}

variable "pvc" {
  type = map(object({
    proxmox_endpoint = string
    proxmox_username = string
    proxmox_password = string
    proxmox_ssh_user = string
  }))
}

variable "vault_token" {}
variable "vault_addr" {}
variable "gitlab_pat" {}

variable "isos_templates_import_path" {
  type        = string
  description = "Filesystem path of the 'import' content directory of the isos-templates datastore on the Proxmox node"
  default     = "/mnt/pve/isos-templates/import"
}