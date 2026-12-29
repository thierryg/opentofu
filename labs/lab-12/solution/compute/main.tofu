language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

module "node" {
  source   = "./modules/node"
  for_each = toset(["builder", "hil"])
  name     = each.key
}

moved {
  from = terraform_data.vm_builder
  to   = module.node["builder"].terraform_data.vm
}

moved {
  from = terraform_data.vm_hil
  to   = module.node["hil"].terraform_data.vm
}

# The network now belongs to its own state. Forget it here, destroy nothing.
removed {
  from = terraform_data.net

  lifecycle {
    destroy = false
  }
}
