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

locals {
  formated_prometheus_extra_labels = join(",", [for k, v in var.formated_prometheus_extra_labels : "${k}:${v}"])
  description                      = <<-EOT
    formated_prometheus_extra_labels: ${local.formated_prometheus_extra_labels}
  EOT
}
resource "proxmox_virtual_environment_vm" "vm" {
  name      = var.name
  node_name = var.node_name

  keyboard_layout = "fr-ch"

  initialization {
    user_account {
      username = var.init_user_username
      password = random_password.init_user.result
      keys     = var.init_ssh_keys
    }

    ip_config {
      ipv4 {
        address = var.ip
        gateway = var.gateway
      }
    }
  }

  cpu {
    cores = var.nb_cpus
    type  = "host"
    #architecture = var.cpu_architecture
  }

  memory {
    dedicated = var.ram_in_bytes
  }

  operating_system {
    type = "l26"
  }
  started             = var.started
  reboot_after_update = false
  migrate             = true

  disk {
    datastore_id = var.volume_name
    file_id      = "${var.image_storage_name}:iso/${var.iso_filename}"
    interface    = "virtio0"
    iothread     = true
    discard      = "on"
    size         = var.disk_size
    backup       = var.main_disk_backup
  }

  dynamic "disk" {
    for_each = var.attached_disk
    content {
      datastore_id = disk.value.datastore_id
      interface    = disk.value.interface
      size         = disk.value.disk_size
      iothread     = disk.value.iothread
      backup       = disk.value.backup

    }
  }

  network_device {
    bridge = "vmbr0"
  }
  agent {
    enabled = var.agent_enable
    timeout = "30s"
  }
  bios = var.bios

  dynamic "usb" {
    for_each = var.enable_usb ? [1] : []
    content {
      host = var.usb_host
      usb3 = var.use_usb3
    }
  }

  description = local.description

  # the init user (name, password, keys) is only set at creation:
  # existing guests keep the one they were created with
  lifecycle {
    ignore_changes = [initialization[0].user_account]
  }
}
output "vm" {
  value = {
    "id" : proxmox_virtual_environment_vm.vm.id
    "ip" : split("/", proxmox_virtual_environment_vm.vm.initialization[0].ip_config[0].ipv4[0].address)[0],
    "username" : proxmox_virtual_environment_vm.vm.initialization[0].user_account[0].username,
    "name" : proxmox_virtual_environment_vm.vm.name,
    "hostname" = "${proxmox_virtual_environment_vm.vm.name}${var.domain_name != "" ? ".${var.domain_name}" : ""}",
    "tags"     = var.tags
    "port" : var.port
  }
}

# HA keeps the guest on node_name, moves it during maintenance and brings it back.
resource "proxmox_haresource" "ha" {
  count = length(var.ha_nodes) > 0 ? 1 : 0

  resource_id = "vm:${proxmox_virtual_environment_vm.vm.id}"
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
    username = proxmox_virtual_environment_vm.vm.initialization[0].user_account[0].username
    password = random_password.init_user.result
  })
}
