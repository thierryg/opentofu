output "name" {
  description = "VM name."
  value       = libvirt_domain.this.name
}

output "address" {
  description = "Static IP address without the prefix length."
  value       = split("/", var.network.address)[0]
}

output "ssh_target" {
  description = "Login target for SSH and Ansible."
  value       = "deploy@${split("/", var.network.address)[0]}"
}
