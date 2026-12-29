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

terraform {
  required_providers {
    hil = {
      source  = "lab.internal/embedded/hil"
      version = "~> 0.1.0"
    }
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.9.9"
    }
  }
}

provider "hil" {}

variable "builder_generation" {
  type        = number
  description = "Increase it to rebuild the builder VM."
  default     = 1
}

# The sstate cache takes hours to rebuild. It outlives every builder.
resource "libvirt_volume" "sstate_cache" {
  name     = "sstate-cache.qcow2"
  pool     = var.contract.pool
  capacity = 20 * 1024 * 1024 * 1024
  target   = { format = { type = "qcow2" } }

  lifecycle {
    prevent_destroy = true
  }
}

module "builder" {
  source = "../modules/kvm-node"

  name              = "${var.contract.pool}-builder-g${var.builder_generation}"
  pool              = var.contract.pool
  base_image_path   = var.contract.base_image_path
  ssh_public_key    = var.ssh_public_key
  data_volume_paths = [libvirt_volume.sstate_cache.path]

  # Demonstration size. A real Yocto builder needs far more, see Module 24.
  size = { vcpu = 2, memory_mib = 768, disk_gib = 20 }

  network = {
    name    = var.contract.network
    address = "${cidrhost(var.contract.subnet, 24)}/24"
    mac     = "52:54:00:77:24:10"
  }
}

resource "hil_board_reservation" "target" {
  board   = "imx8mp-01"
  owner   = module.builder.name
  purpose = "smoke test"
}

output "builder" {
  value = module.builder.ssh_target
}

output "console" {
  value = hil_board_reservation.target.console_url
}
