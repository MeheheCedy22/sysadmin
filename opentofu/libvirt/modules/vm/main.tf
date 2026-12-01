# Generic cloud-init VM on KVM/libvirt, optionally configured by Ansible.

terraform {
  required_version = ">= 1.6.0"
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.9.9"
    }
  }
}

locals {
  # Shared download cache, so every VM using the same image fetches it only once
  image_file      = pathexpand("~/.cache/sysadmin-iac/images/${replace(basename(var.image_url), "/\\.(tar\\.xz|tar\\.gz|tar|qcow2|img|raw)$/", "")}.qcow2")
  ssh_public_key  = trimspace(file(pathexpand(var.ssh_public_key_path)))
  ssh_private_key = trimsuffix(pathexpand(var.ssh_public_key_path), ".pub")
  ip              = try([for a in data.libvirt_domain_interface_addresses.this.interfaces[0].addrs : a.addr if a.type == "ipv4"][0], null)
  playbook_dir    = var.playbook == null ? null : dirname(var.playbook)
}

# --- Image ---
resource "terraform_data" "image" {
  input = local.image_file
  provisioner "local-exec" {
    command = "${path.module}/scripts/fetch-image.sh '${var.image_url}' '${local.image_file}'"
  }
}

resource "libvirt_volume" "base" {
  name   = "${var.name}-base.qcow2"
  pool   = var.pool
  target = { format = { type = "qcow2" } }
  create = { content = { url = terraform_data.image.output } }
}

# Copy-on-write overlay on top of the read-only base image
resource "libvirt_volume" "disk" {
  name          = "${var.name}.qcow2"
  pool          = var.pool
  target        = { format = { type = "qcow2" } }
  capacity      = var.disk_gib
  capacity_unit = "GiB"
  backing_store = {
    path   = libvirt_volume.base.path
    format = { type = "qcow2" }
  }
}

# --- cloud-init: hostname, SSH key, optional console password ---
resource "libvirt_cloudinit_disk" "seed" {
  name      = "${var.name}-cloudinit"
  meta_data = yamlencode({ instance-id = var.name, local-hostname = var.name })
  # Explicit DHCP: some images (Kali) disable cloud-init's fallback network config
  network_config = yamlencode({
    version   = 2
    ethernets = { primary = { match = { name = "e*" }, dhcp4 = true } }
  })
  user_data = "#cloud-config\n${yamlencode(merge(
    {
      hostname            = var.name
      ssh_authorized_keys = [local.ssh_public_key] # goes to the image's default user
    },
    var.password == null ? {} : {
      chpasswd = { expire = false, users = [{ name = var.user, password = var.password, type = "text" }] }
    },
  ))}"
}

resource "libvirt_volume" "seed" {
  name   = "${var.name}-cloudinit.iso"
  pool   = var.pool
  create = { content = { url = libvirt_cloudinit_disk.seed.path } }
}

# --- VM ---
resource "libvirt_domain" "this" {
  name        = var.name
  type        = "kvm"
  vcpu        = var.cpus
  memory      = var.memory_mib
  memory_unit = "MiB"
  running     = true

  # The provider adds no defaults: without ACPI/APIC a q35 guest hangs while probing devices
  features = { acpi = true, apic = {} }
  cpu      = { mode = "host-passthrough" }
  os = {
    type         = "hvm"
    type_arch    = "x86_64"
    type_machine = "q35"
  }

  devices = {
    disks = [
      {
        source = { volume = { pool = libvirt_volume.disk.pool, volume = libvirt_volume.disk.name } }
        target = { dev = "vda", bus = "virtio" }
        driver = { type = "qcow2" }
      },
      {
        device = "cdrom"
        source = { volume = { pool = libvirt_volume.seed.pool, volume = libvirt_volume.seed.name } }
        target = { dev = "sda", bus = "sata" }
      },
    ]

    interfaces = [{
      model       = { type = "virtio" }
      source      = { network = { network = var.network } }
      wait_for_ip = { source = "lease", network = "0.0.0.0/0" } # IPv4 only
    }]

    channels = [
      { # qemu-guest-agent: clean shutdown, fs freeze for snapshots, IP reporting
        source = { unix = {} }
        target = { virt_io = { name = "org.qemu.guest_agent.0" } }
      },
      { # spice-vdagent: clipboard + display auto-resize on desktop guests
        source = { spice_vmc = true }
        target = { virt_io = { name = "com.redhat.spice.0" } }
      },
    ]

    graphics = [{ spice = { auto_port = true, listen = "127.0.0.1" } }]
    videos   = [{ model = { type = "virtio" } }]
  }
}

data "libvirt_domain_interface_addresses" "this" {
  domain = libvirt_domain.this.uuid
  source = "lease"
}

# --- Configuration (Ansible) ---
resource "terraform_data" "ansible" {
  count = var.playbook == null ? 0 : 1

  triggers_replace = [
    libvirt_domain.this.uuid,
    jsonencode(var.ansible_vars),
    sha256(join("", [for f in sort(fileset(local.playbook_dir, "**")) : filesha256("${local.playbook_dir}/${f}")])),
  ]

  provisioner "local-exec" {
    command = join(" ", [
      "ansible-playbook -i '${local.ip},' --private-key '${local.ssh_private_key}'",
      "--ssh-extra-args='-o IdentitiesOnly=yes -o UserKnownHostsFile=/dev/null'", # '=' required: value starts with '-'
      "-e \"$EXTRA_VARS\" '${var.playbook}'",
    ])
    environment = {
      EXTRA_VARS                 = jsonencode(merge(var.ansible_vars, { ansible_user = var.user }))
      ANSIBLE_HOST_KEY_CHECKING  = "False"
      ANSIBLE_FORCE_COLOR        = "1"
      ANSIBLE_NOCOWS             = "1"
      ANSIBLE_PYTHON_INTERPRETER = "auto_silent"
    }
  }
}
