variable "name" {
  type        = string
  description = "VM name. Also used as the hostname and as a prefix for its volumes."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{1,30}$", var.name))
    error_message = "The name must be 2-31 characters: lowercase letters, digits, and hyphens, starting with a letter."
  }
}

variable "pool" {
  type        = string
  description = "Existing libvirt storage pool."
}

variable "base_image_path" {
  type        = string
  description = "Absolute path of the backing qcow2 image on the hypervisor."

  validation {
    condition     = startswith(var.base_image_path, "/")
    error_message = "The backing image path must be absolute."
  }
}

variable "network" {
  type = object({
    name    = string
    address = string # CIDR notation, for example 10.77.0.10/24
    mac     = string
    gateway = optional(string)
  })
  description = "Network attachment with a static address."

  validation {
    condition     = can(cidrhost(var.network.address, 0)) && can(regex("/", var.network.address))
    error_message = "The address must use CIDR notation, such as 10.77.0.10/24."
  }
}

variable "size" {
  type = object({
    vcpu       = optional(number, 1)
    memory_mib = optional(number, 512)
    disk_gib   = optional(number, 8)
  })
  description = "Compute and root disk size."
  default     = {}

  validation {
    condition     = var.size.memory_mib >= 512
    error_message = "Debian 12 cloud images need at least 512 MiB of memory."
  }
}

variable "ssh_public_key" {
  type        = string
  description = "OpenSSH public key for the deploy account."

  validation {
    condition     = startswith(var.ssh_public_key, "ssh-ed25519 ")
    error_message = "Only ed25519 keys are accepted."
  }
}

variable "data_volume_paths" {
  type        = list(string)
  description = "Paths of existing qcow2 volumes to attach. The caller owns them, so replacing the VM never deletes them."
  default     = []
}
