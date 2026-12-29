# Secrets are read from vault.infra at plan/apply time and never stored in the state or plan.
# The token comes from the environment (VAULT_TOKEN or ~/.vault-token, set by `vault login`).
provider "vault" {
  alias            = "infra"
  address          = "https://vault.infra.twop.ch"
  skip_child_token = true
}

# vault_kv_secret_v2 can't decode nested values (database, pvc). generic_secret on the
# KV v2 data/ path returns the secret as plain JSON
ephemeral "vault_generic_secret" "terraform" {
  provider = vault.infra
  path     = "repos/data/homelab/terraform/vault/infra/variables.auto.tfvars.json"
}

locals {
  secrets = jsondecode(ephemeral.vault_generic_secret.terraform.data_json)
}
