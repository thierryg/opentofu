language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

variable "contract" {
  type = object({
    pool            = string
    base_image_path = string
    network         = string
    subnet          = string
  })
  description = "Output of the network stack."
}

variable "ssh_public_key" {
  type        = string
  description = "Key for the deploy account."
}

module "node" {
  source = "../modules/kvm-node"

  name            = "${var.contract.pool}-web"
  pool            = var.contract.pool
  base_image_path = var.contract.base_image_path
  ssh_public_key  = var.ssh_public_key

  network = {
    name    = var.contract.network
    address = "${cidrhost(var.contract.subnet, 23)}/24"
    mac     = "52:54:00:77:23:10"
  }
}

# A JSON document is valid YAML, so Ansible reads this as an inventory.
output "ansible_inventory" {
  value = jsonencode({
    hardened = {
      hosts = {
        (module.node.name) = {
          ansible_host = module.node.address
          ansible_user = "deploy"
        }
      }
    }
  })
}
