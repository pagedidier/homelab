# Terraform Proxmox Configuration

This configuration manages Proxmox VMs and containers, and generates an Ansible inventory file for easier management.

## Ansible Integration

The configuration automatically generates an Ansible inventory file in YAML format based on the deployed infrastructure:

- Located at: `./ansible/inventory.yml`
- Generated after each `terraform apply`
- Organizes hosts into logical groups:
  - `k3s_cluster`: All Kubernetes nodes
  - `docker_swarm`: All Docker Swarm nodes
  - `containers`: All LXC containers, with subgroups for specific purposes

### Using the Generated Inventory

Once generated, you can use the inventory with Ansible commands:

```bash
# Test connectivity to all hosts
ansible -i ansible/inventory.yml all -m ping

# Run a playbook against a specific group
ansible-playbook -i ansible/inventory.yml playbooks/your-playbook.yml -l k3s_cluster
```

## Ubuntu 26.04 image with qemu-guest-agent

`proxmox.tf` downloads the Ubuntu 26.04 (`resolute`) cloud image, then `terraform_data.ubuntu_2604_cloud_image_qga`
runs `templates/ubuntu-cloudimg-qga.sh` on `proxmox11` over SSH (`virt-customize`) to produce
`ubuntu-26.04-cloudimg-amd64-qga.qcow2` in the `isos-templates` datastore (shared by the whole cluster).
The image has `qemu-guest-agent` installed and enabled, and SSH host keys, machine-id and cloud-init state cleaned.
The datastore path can be changed with `isos_templates_import_path`.

New VMs opt in per instance. Existing VMs keep the noble image (changing `iso_filename` on a running VM replaces its disk):

```hcl
module "example" {
  source       = "./modules/vm_ci"
  iso_filename = "ubuntu-26.04-cloudimg-amd64-qga.qcow2"
  # ...
}
```

Migration follow-ups:

- Check Ansible roles (`ufw`, `geoblocking`, `haproxy`, `keepalived`, `k3s`, `swarm`, Docker repo) on 26.04.
- Replace VMs with new ones in this order: stateless VMs, k3s agents/servers, swarm nodes, `nlb` last (keepalived failover).
- LXC containers are out of scope.
