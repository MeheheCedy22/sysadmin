# Override with -var name=value, or put them in terraform.tfvars (git-ignored).

variable "kali_version" {
  description = "Kali cloud image release, see https://kali.download/cloud-images/. Changing it recreates the VM."
  type        = string
  default     = "2026.3"
}

variable "kali_mirror" {
  description = "Base URL of the Kali cloud images (must contain kali-<version>/ directories with SHA256SUMS)."
  type        = string
  default     = "https://kali.download/cloud-images"
}

variable "name" {
  description = "VM name and hostname."
  type        = string
  default     = "kali-gui"
}

variable "cpus" {
  type    = number
  default = 4
}

variable "memory_mib" {
  type    = number
  default = 4096
}

variable "disk_gib" {
  description = "Disk size, at least 25 (the image's size)."
  type        = number
  default     = 50
}

variable "password" {
  description = "Password of the kali user for console/desktop login. SSH always uses your key."
  type        = string
  default     = "kali"
  sensitive   = true
}

variable "ssh_public_key_path" {
  type    = string
  default = "~/.ssh/id_ed25519.pub"
}

variable "extra_packages" {
  description = "Additional apt packages, e.g. [\"kali-linux-headless\"] for the default Kali toolset."
  type        = list(string)
  default     = []
}

variable "libvirt_uri" {
  type    = string
  default = "qemu:///system"
}

variable "network" {
  description = "libvirt network (default = NAT 192.168.122.0/24)."
  type        = string
  default     = "default"
}

variable "pool" {
  description = "libvirt storage pool."
  type        = string
  default     = "default"
}
