module "anywhere" {
  source    = "./modules/vm"
  name      = "anywhere"
  node_name = module.proxmox11.proxmox_data.node_name
  ha_nodes  = local.ha_nodes

  init_ssh_keys      = local.init_ssh_keys
  init_user_username = local.init_user_username
  ram_in_bytes       = 8192
  ip                 = "192.168.200.1/16"
  gateway            = "192.168.0.254"
  volume_name        = "vm-disks"
  domain_name        = infomaniak_zone.twop.fqdn
  main_disk_backup   = false
  started            = false
  tags               = []
}
