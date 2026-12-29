# 2.0.0: "name" became part of a typed object, and the resource was renamed.
# The moved block makes the rename safe. The input change is still breaking.
variable "node" {
  type = object({
    name = string
    role = optional(string, "build")
  })
  description = "Node definition."
}

moved {
  from = terraform_data.node
  to   = terraform_data.this
}

resource "terraform_data" "this" {
  input = { name = var.node.name }
}

output "name" {
  description = "Node name."
  value       = terraform_data.this.output.name
}

output "role" {
  description = "Node role."
  value       = var.node.role
}
