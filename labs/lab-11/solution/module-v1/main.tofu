variable "name" {
  type        = string
  description = "Node name."
}

resource "terraform_data" "node" {
  input = { name = var.name }
}

output "name" {
  description = "Node name."
  value       = terraform_data.node.output.name
}
