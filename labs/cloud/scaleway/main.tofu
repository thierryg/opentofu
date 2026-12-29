# Instance with a restrictive security group.
terraform {
  required_providers {
    scaleway = {
      source  = "scaleway/scaleway"
      version = "~> 2.96"
    }
  }
}

provider "scaleway" {
  region = "fr-par"
  zone   = "fr-par-2"
}

variable "admin_cidr" {
  type = string
}

resource "scaleway_instance_security_group" "ssh" {
  name                    = "ssh-from-admin"
  inbound_default_policy  = "drop"
  outbound_default_policy = "accept"

  inbound_rule {
    action   = "accept"
    port     = 22
    ip_range = var.admin_cidr
  }
}

resource "scaleway_instance_server" "builder" {
  name              = "builder"
  type              = "PLAY2-MICRO"
  image             = "debian_bookworm"
  security_group_id = scaleway_instance_security_group.ssh.id
  tags              = ["opentofu", "lab"]
}
