# Shared Ansible material, e.g. the SSH public keys of the init user (ansible/ssh_keys),
# read by terraform/infra
# created by hand so that terraform/infra can read ansible/ssh_keys before this layer is applied
import {
  to = vault_mount.ansible
  id = "ansible"
}

resource "vault_mount" "ansible" {
  path        = "ansible"
  type        = "kv"
  options     = { version = "2" }
  description = "Shared Ansible secrets (init user SSH keys)"
}
