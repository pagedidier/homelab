variable "registry_server" {
  default = "registry.gitlab.com"
}
variable "domain_name" {}

variable "database_endpoint" {
  type    = string
  default = "database.prod.twop.ch:3306"
}

variable "uptimekuma_telegram_chat_id" {
  type = string
}
