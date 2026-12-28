
variable "gitlab_pat" {
  default = ""
}

variable "registry_server" {
  default = "registry.gitlab.com"
}
variable "domain_name" {}
variable "vault_token" {}
variable "vault_addr" {}

variable "database" {
  type = map(object({
    endpoint = string
    username = string
    password = string
  }))
}
variable "infomaniak_token" {
  type = string
}

variable "uptimekuma_addr" {
  type = string
}

variable "uptimekuma_username" {
  type = string
}

variable "uptimekuma_password" {
  type = string
  sensitive = true
}

variable "uptimekuma_telegram_bot_token" {
  type = string
}

variable "uptimekuma_telegram_chat_id" {
  type = string
}

variable "exoscale_api_key" {
  type = string
}

variable "exoscale_api_secret" {
  type      = string
  sensitive = true
}

