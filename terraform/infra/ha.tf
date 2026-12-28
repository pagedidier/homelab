# Proxmox HA is set per guest with `ha_nodes` on the vm, vm_ci and ct modules.
# Every guest gets it except the k3s VMs: their disks are local and the
# pve-rolling-upgrade playbook drains and restarts them itself.

locals {
  ha_nodes = [
    module.proxmox11.proxmox_data.node_name,
    module.proxmox12.proxmox_data.node_name,
    module.proxmox13.proxmox_data.node_name,
  ]
}

# Adopt the HA objects left over from the old ha_group setup. The old rule
# only held ct:113; importing it here replaces it with ha-vpn, since a
# resource can only be in one node-affinity rule. Remove once applied.
import {
  to = module.vpn.proxmox_haresource.ha[0]
  id = "ct:113"
}

import {
  to = module.vpn.proxmox_harule.ha[0]
  id = "ha-group-main"
}
