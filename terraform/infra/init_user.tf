# Init user created on new VMs and containers (cloud-init / LXC user_account).
# Existing guests keep the user and keys they were created with (ignore_changes in the modules).
locals {
  init_user_username = "ansible"
  init_ssh_keys      = jsondecode(data.vault_generic_secret.ssh_keys.data_json).authorized_keys

  # user the existing vm_ci guests (k3s servers, nlb01) were created with: kept for the inventory
  legacy_init_user_username = "ubuntu"
}

# Single place for the SSH public keys: ansible/ssh_keys on vault.infra
# ({"authorized_keys": ["ssh-ed25519 ...", ...]})
data "vault_generic_secret" "ssh_keys" {
  path = "ansible/ssh_keys"
}
