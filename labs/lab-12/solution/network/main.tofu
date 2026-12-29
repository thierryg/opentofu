language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

variable "network_id" {
  type        = string
  description = "ID of the network that already exists."
}

import {
  to = terraform_data.net
  id = var.network_id
}

resource "terraform_data" "net" {}
