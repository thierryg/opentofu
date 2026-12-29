language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

variable "work_seconds" {
  type        = number
  description = "Simulated API latency of each node."
  default     = 1
}

locals {
  names = { network = "lab", controller = "hil" }
}

resource "terraform_data" "network" {
  input = { name = local.names.network, controller = local.names.controller }
}

resource "terraform_data" "node" {
  for_each = toset(["n1", "n2", "n3", "n4", "n5", "n6"])
  input    = "${each.key}.${terraform_data.network.output.name}"

  # A provisioner stands in for a slow API. Do not copy this into real code.
  provisioner "local-exec" {
    command = "sleep ${var.work_seconds}"
  }
}

resource "terraform_data" "controller" {
  input      = local.names.controller
  depends_on = [terraform_data.node]
}
