# Kali with the Xfce desktop (official cloud image + desktop packages) on KVM/libvirt, customized by Ansible.

terraform {
  required_version = ">= 1.6.0"
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.9.9"
    }
  }
}

provider "libvirt" {
  uri = var.libvirt_uri
}

module "vm" {
  source = "../modules/vm"

  name                = var.name
  image_url           = "${var.kali_mirror}/kali-${var.kali_version}/kali-linux-${var.kali_version}-cloud-genericcloud-amd64.tar.xz"
  user                = "kali"
  password            = var.password
  ssh_public_key_path = var.ssh_public_key_path
  cpus                = var.cpus
  memory_mib          = var.memory_mib
  disk_gib            = var.disk_gib
  network             = var.network
  pool                = var.pool

  playbook     = abspath("${path.module}/../../../ansible/kali.yml")
  ansible_vars = { desktop = true, extra_packages = var.extra_packages }
}

output "ip" {
  value = module.vm.ip
}

output "ssh" {
  description = "Run with: eval \"$(tofu output -raw ssh)\""
  value       = module.vm.ssh
}
