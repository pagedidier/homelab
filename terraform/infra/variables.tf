variable "isos_templates_import_path" {
  type        = string
  description = "Filesystem path of the 'import' content directory of the isos-templates datastore on the Proxmox node"
  default     = "/mnt/pve/isos-templates/import"
}