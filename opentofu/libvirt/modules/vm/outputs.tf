output "name" {
  value = libvirt_domain.this.name
}

output "ip" {
  value = local.ip
}

output "ssh" {
  description = "SSH command; run with: eval \"$(tofu output -raw ssh)\""
  # null while the VM is stopped or has no lease (an interpolated null would break plan/destroy)
  value = local.ip == null ? null : "ssh -i ${local.ssh_private_key} -o IdentitiesOnly=yes -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null ${var.user}@${local.ip}"
}
