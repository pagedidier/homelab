variable "server_name" {
  type = string
}
variable "auth_path" {
  type = string
}
variable "kv_mount" {
  type = string
}
variable "gitlab_group" {
  type = string
}
variable "gitlab_token_scopes" {
  type    = list(string)
  default = ["read_registry"]
}
