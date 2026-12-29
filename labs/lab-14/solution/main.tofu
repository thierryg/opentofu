language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

terraform {
  required_providers {
    hil = {
      source  = "lab.internal/embedded/hil"
      version = "~> 0.1.0"
    }
  }
}

# Endpoint and token come from HIL_ENDPOINT and HIL_TOKEN.
provider "hil" {}

variable "owner" {
  type    = string
  default = "kernel-ci"
}

data "hil_boards" "arm64" {
  arch = "arm64"
}

resource "hil_board_reservation" "target" {
  board   = data.hil_boards.arm64.names[0]
  owner   = var.owner
  purpose = "boot test"
}

output "console" {
  value = hil_board_reservation.target.console_url
}
