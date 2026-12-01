variable "name" {
  description = "VM (libvirt domain) name, also used as hostname and volume name prefix."
  type        = string
}

variable "image_url" {
  description = "Cloud image URL (.qcow2/.img, or .tar.xz with a disk.raw inside). A SHA256SUMS or SHA512SUMS file must sit next to it."
  type        = string
}

variable "user" {
  description = "The image's cloud-init default user (kali, debian, ubuntu, ...). Gets your SSH key and is used by Ansible."
  type        = string
}

variable "cpus" {
  type    = number
  default = 2
}

variable "memory_mib" {
  type    = number
  default = 2048
}

variable "disk_gib" {
  description = "Disk size; must be >= the image's virtual size. The root partition grows to fill it on first boot."
  type        = number
  default     = 30
}

variable "network" {
  description = "libvirt network to attach to."
  type        = string
  default     = "default"
}

variable "pool" {
  description = "libvirt storage pool for the VM's volumes."
  type        = string
  default     = "default"
}

variable "ssh_public_key_path" {
  description = "Public key authorized for var.user. The matching private key (same path without .pub) is used for SSH and Ansible."
  type        = string
  default     = "~/.ssh/id_ed25519.pub"
}

variable "password" {
  description = "Optional password for var.user, for console/desktop login only (SSH password auth stays off)."
  type        = string
  default     = null
  sensitive   = true
}

variable "playbook" {
  description = "Optional Ansible playbook run against the VM after it boots, and again whenever anything in its directory changes."
  type        = string
  default     = null
}

variable "ansible_vars" {
  description = "Extra variables passed to the playbook."
  type        = any
  default     = {}
}
