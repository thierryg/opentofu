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

  encryption {
    key_provider "openbao" "transit" {
      key_name = "capstone"
    }
    method "aes_gcm" "transit" {
      keys = key_provider.openbao.transit
    }
    state {
      method   = method.aes_gcm.transit
      enforced = true
    }
    plan {
      method   = method.aes_gcm.transit
      enforced = true
    }
  }
}

provider "hil" {}

locals {
  nodes = {
    builder    = { host = 26, size = { vcpu = 2, memory_mib = 768, disk_gib = 20 }, volumes = [libvirt_volume.cache.path] }
    controller = { host = 27, size = {}, volumes = [] }
  }
}

resource "libvirt_volume" "cache" {
  name     = "build-cache.qcow2"
  pool     = var.contract.pool
  capacity = 20 * 1024 * 1024 * 1024
  target   = { format = { type = "qcow2" } }
}

module "node" {
  source   = "../modules/kvm-node"
  for_each = local.nodes

  name              = "${var.contract.pool}-${each.key}"
  pool              = var.contract.pool
  base_image_path   = var.contract.base_image_path
  ssh_public_key    = var.ssh_public_key
  size              = each.value.size
  data_volume_paths = each.value.volumes

  network = {
    name    = var.contract.network
    address = "${cidrhost(var.contract.subnet, each.value.host)}/24"
    mac     = format("52:54:00:77:26:%02x", each.value.host)
  }
}

resource "hil_board_reservation" "target" {
  board   = "visionfive2-01"
  owner   = module.node["builder"].name
  purpose = "capstone"
}

output "ssh" {
  value = { for role, node in module.node : role => node.ssh_target }
}
