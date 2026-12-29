resource "proxmox_virtual_environment_download_file" "ubuntu_cloud_image" {
  content_type = "import"
  datastore_id = "isos-templates"
  node_name    = module.proxmox11.proxmox_data.node_name
  url          = "https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img"
  file_name    = "noble-server-cloudimg-amd64.qcow2"
  overwrite    = false
}
resource "proxmox_virtual_environment_download_file" "debian_cloud_image" {
  content_type = "import"
  datastore_id = "isos-templates"
  node_name    = module.proxmox11.proxmox_data.node_name
  url          = "https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-genericcloud-amd64.qcow2"
  file_name    = "debian-12-genericcloud-amd64.qcow2"
  overwrite    = false
}

resource "proxmox_virtual_environment_download_file" "debian_generic_image" {
  content_type = "import"
  datastore_id = "isos-templates"
  node_name    = module.proxmox11.proxmox_data.node_name
  url          = "https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-generic-amd64.qcow2"
  file_name    = "debian-12-generic-amd64.qcow2"
  overwrite    = false
}

resource "proxmox_virtual_environment_download_file" "debian_nocloud_image" {
  content_type = "import"
  datastore_id = "isos-templates"
  node_name    = module.proxmox11.proxmox_data.node_name
  url          = "https://cloud.debian.org/images/cloud/bookworm/latest/debian-12-nocloud-amd64.qcow2"
  file_name    = "debian-12-nocloud-amd64.qcow2"
  overwrite    = false
}

# Ubuntu 26.04 (resolute) base image, downloaded as-is. Not used directly by VMs.
resource "proxmox_virtual_environment_download_file" "ubuntu_2604_cloud_image" {
  content_type = "import"
  datastore_id = "isos-templates"
  node_name    = module.proxmox11.proxmox_data.node_name
  url          = "https://cloud-images.ubuntu.com/resolute/current/resolute-server-cloudimg-amd64.img"
  file_name    = "resolute-server-cloudimg-amd64.qcow2"
  overwrite    = false
}

# Ubuntu 26.04 (resolute) LXC template. isos-templates is shared by the whole cluster.
# Use it in ct with: file_template_id = "isos-templates:vztmpl/ubuntu-26.04-standard_26.04-1_amd64.tar.zst"
resource "proxmox_virtual_environment_download_file" "resolute_server_cloudimg_root" {
  content_type = "vztmpl"
  datastore_id = "isos-templates"
  node_name    = module.proxmox11.proxmox_data.node_name
  url          = "http://download.proxmox.com/images/system/ubuntu-26.04-standard_26.04-1_amd64.tar.zst"
  file_name    = "ubuntu-26.04-standard_26.04-1_amd64.tar.zst"
  overwrite    = false
}

# Derives "ubuntu-26.04-cloudimg-amd64-qga.qcow2" (qemu-guest-agent installed and enabled)
# from the base image, on the Proxmox node. isos-templates is shared by the whole cluster.
# Use it in vm_ci with: iso_filename = "ubuntu-26.04-cloudimg-amd64-qga.qcow2"
resource "terraform_data" "ubuntu_2604_cloud_image_qga" {
  triggers_replace = [
    proxmox_virtual_environment_download_file.ubuntu_2604_cloud_image.id,
    filesha256("${path.module}/../../templates/ubuntu-cloudimg-qga.sh"),
  ]

  connection {
    type  = "ssh"
    host  = module.proxmox11.proxmox.ip
    user  = module.proxmox11.proxmox.username
    port  = module.proxmox11.proxmox.port
    agent = true
  }

  provisioner "file" {
    source      = "${path.module}/../../templates/ubuntu-cloudimg-qga.sh"
    destination = "/tmp/ubuntu-cloudimg-qga.sh"
  }

  provisioner "remote-exec" {
    inline = [
      "set -e",
      "command -v virt-customize >/dev/null || (apt-get update && apt-get install -y libguestfs-tools)",
      "sh /tmp/ubuntu-cloudimg-qga.sh '${var.isos_templates_import_path}/resolute-server-cloudimg-amd64.qcow2' '${var.isos_templates_import_path}/ubuntu-26.04-cloudimg-amd64-qga.qcow2'",
      "rm -f /tmp/ubuntu-cloudimg-qga.sh",
    ]
  }
}

