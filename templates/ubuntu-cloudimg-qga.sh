#!/bin/sh
# Build an Ubuntu cloud image with qemu-guest-agent pre-installed and enabled.
# Usage: ubuntu-cloudimg-qga.sh <source-image> <output-image>
# Requires libguestfs-tools (virt-customize). Run on the Proxmox node by Terraform
# (terraform/infra/proxmox.tf, terraform_data.ubuntu_2604_cloud_image_qga).
set -eu

SRC="$1"
OUT="$2"

if [ -f "$OUT" ]; then
  echo "$OUT already exists, nothing to do"
  exit 0
fi

TMP="${OUT}.tmp"
cp "$SRC" "$TMP"

virt-customize -a "$TMP" \
  --update \
  --install qemu-guest-agent \
  --run-command 'systemctl enable qemu-guest-agent' \
  --run-command 'apt-get clean' \
  --run-command 'find /var/log -type f -exec truncate -s 0 {} +' \
  --run-command 'rm -f /etc/ssh/ssh_host_*' \
  --run-command 'truncate -s 0 /etc/machine-id' \
  --run-command 'cloud-init clean' \
  --selinux-relabel

mv "$TMP" "$OUT"
