terraform {
  required_providers {
    proxmox = {
      source  = "bpg/proxmox"
      version = "0.127.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
    vault = {
      source  = "hashicorp/vault"
      version = "5.14.0"
    }
  }
}

resource "proxmox_virtual_environment_container" "ct" {
  node_name = var.node_name

  # newer linux distributions require unprivileged user namespaces
  features {
    nesting = true
  }

  started = var.started

  initialization {
    hostname = var.name
    user_account {
      password = random_password.init_user.result
      keys     = var.init_ssh_keys
    }

    ip_config {
      ipv4 {
        address = var.use_dhcp ? "dhcp" : var.ip
        gateway = var.use_dhcp ? null : var.gateway
      }
    }
  }

  disk {
    datastore_id = var.volume_name
    size         = var.disk_size
  }

  cpu {
    cores = var.cpu_cores
  }

  memory {
    dedicated = var.memory
    swap      = var.swap
  }

  operating_system {
    template_file_id = var.file_template_id
    type             = var.operating_system_type
  }

  network_interface {
    name   = var.network_interface_name
    bridge = var.network_interface_bridge
  }

  unprivileged = true

  # the init user (name, password, keys) is only set at creation:
  # existing guests keep the one they were created with
  lifecycle {
    ignore_changes = [initialization[0].user_account]
  }

}

data "external" "container_ip" {
  count = var.use_dhcp ? 1 : 0
  program = [
    "ssh", "root@${var.node_ip}", "pct", "exec", proxmox_virtual_environment_container.ct.id, "--", "hostname", "-I",
    "|", "awk",
    "'{print \"{\\\"ip\\\":\\\"\"$1\"\\\"}\"}'",
  ]
}

output "container" {
  value = {
    "id" : proxmox_virtual_environment_container.ct.id
    "ip" : var.use_dhcp ? data.external.container_ip[0].result.ip : split("/", proxmox_virtual_environment_container.ct.initialization[0].ip_config[0].ipv4[0].address)[0],
    "username" : var.username
    "port" : var.port
    "name" : var.name
    "hostname" = "${var.name}${var.domain_name != "" ? ".${var.domain_name}" : ""}"
    "tags"     = var.tags
  }
}

/*resource "vault_kv_secret_v2" "ct_ansible_secrets" {
  mount                      = var.secret_mount
  name                       = var.name
  delete_all_versions        = true
  data_json                  = jsonencode(
    {
      ansible_host       = var.name,
      ansible_user = "root",
    }
  )
  disable_read = true
  custom_metadata {
    max_versions = 5
    data = {
      terraform_managed = true
    }
  }
}*/

# HA keeps the guest on node_name, moves it during maintenance and brings it back.
resource "proxmox_haresource" "ha" {
  count = length(var.ha_nodes) > 0 ? 1 : 0

  resource_id = "ct:${proxmox_virtual_environment_container.ct.id}"
  state       = var.started ? "started" : "stopped"
  comment     = "Managed by Terraform"
}

resource "proxmox_harule" "ha" {
  count = length(var.ha_nodes) > 0 ? 1 : 0

  rule      = "ha-${replace(var.name, ".", "-")}"
  type      = "node-affinity"
  nodes     = { for n in var.ha_nodes : n => n == var.node_name ? 2 : 1 }
  strict    = false
  resources = [proxmox_haresource.ha[0].resource_id]
  comment   = "Managed by Terraform"
}

# Init user password, one per server, readable by the server's own approle (servers/<name>/*)
resource "random_password" "init_user" {
  length           = 32
  override_special = "-_.+="
}

resource "vault_kv_secret_v2" "init_user" {
  mount = var.secrets_mount
  name  = "${var.name}/init_user"
  data_json = jsonencode({
    username = var.username
    password = random_password.init_user.result
  })
}
