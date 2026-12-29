# Isolated lab network, storage pool, and base image. Labs that create VMs
# build on this stack. There is no forward block: guests cannot reach the
# Internet or the physical network, only the hypervisor.
language {
  compatible_with {
    opentofu = ">= 1.12.0"
  }
}

terraform {
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt"
      version = "~> 0.9.9"
    }
  }
}

variable "prefix" {
  type        = string
  description = "Prefix for every libvirt object, so the lab never touches existing ones."
  default     = "otlab"
}

variable "libvirt_uri" {
  type    = string
  default = "qemu:///system"
}

variable "base_image" {
  type        = string
  description = "Local path of a verified Debian 12 genericcloud qcow2 image."
}

variable "subnet" {
  type    = string
  default = "10.77.0.0/24"
}

provider "libvirt" {
  uri = var.libvirt_uri
}

resource "libvirt_pool" "lab" {
  name   = var.prefix
  type   = "dir"
  target = { path = "/var/lib/libvirt/images/${var.prefix}" }
}

resource "libvirt_volume" "base" {
  name = "debian-12-base.qcow2"
  pool = libvirt_pool.lab.name
  target = {
    format = { type = "qcow2" }
    # The QEMU user must read the backing file. The default mode is 0600.
    permissions = { mode = "0644" }
  }
  create = { content = { url = var.base_image } }
}

resource "libvirt_network" "lab" {
  name      = var.prefix
  autostart = false
  bridge    = { name = "${var.prefix}0", stp = "on" }
  ips = [{
    address = cidrhost(var.subnet, 1)
    prefix  = tonumber(split("/", var.subnet)[1])
  }]
}

# This output is the published contract between the network and compute stacks.
output "contract" {
  value = {
    pool            = libvirt_pool.lab.name
    base_image_path = libvirt_volume.base.path
    network         = libvirt_network.lab.name
    subnet          = var.subnet
  }
}
