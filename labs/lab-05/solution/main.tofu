language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

variable "subnet" {
  type        = string
  description = "IPv4 subnet of the lab network."
  default     = "10.77.0.0/24"

  validation {
    condition     = can(cidrnetmask(var.subnet))
    error_message = "The subnet must be a valid IPv4 CIDR block."
  }
}

variable "nodes" {
  type = map(object({
    role       = string
    host_index = number
    memory_mib = optional(number, 1024)
  }))
  description = "Virtual machines, keyed by hostname."
  default = {
    builder = { role = "build", host_index = 10, memory_mib = 8192 }
    cache   = { role = "cache", host_index = 11, memory_mib = 2048 }
    hil     = { role = "controller", host_index = 12 }
  }

  validation {
    condition     = alltrue([for n in values(var.nodes) : contains(["build", "cache", "controller"], n.role)])
    error_message = "Each role must be build, cache, or controller."
  }
  validation {
    condition     = length(distinct(values(var.nodes)[*].host_index)) == length(var.nodes)
    error_message = "Two nodes share the same host_index."
  }
  # Cross-variable validation: every address must exist in var.subnet.
  validation {
    condition     = alltrue([for n in values(var.nodes) : can(cidrhost(var.subnet, n.host_index))])
    error_message = "At least one host_index does not fit in the subnet."
  }
}

variable "memory_budget_mib" {
  type        = number
  description = "Memory available on the hypervisor for this topology."
  default     = 12288
}

locals {
  addresses = { for name, node in var.nodes : name => cidrhost(var.subnet, node.host_index) }
}

resource "terraform_data" "node" {
  for_each = var.nodes

  input = {
    hostname = each.key
    address  = local.addresses[each.key]
    memory   = each.value.memory_mib
  }

  lifecycle {
    precondition {
      condition     = sum(values(var.nodes)[*].memory_mib) <= var.memory_budget_mib
      error_message = "The topology needs more memory than the hypervisor budget."
    }
    postcondition {
      condition     = self.output.address != cidrhost(var.subnet, 1)
      error_message = "${each.key} uses the gateway address."
    }
  }
}

output "inventory" {
  value = { for name, node in terraform_data.node : name => node.output.address }
}
