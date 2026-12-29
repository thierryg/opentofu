# Droplet behind a firewall.
terraform {
  required_providers {
    digitalocean = {
      source  = "digitalocean/digitalocean"
      version = "~> 2.115"
    }
  }
}

# Credential: DIGITALOCEAN_TOKEN.
provider "digitalocean" {}

variable "admin_cidr" {
  type = string
}

resource "digitalocean_droplet" "web" {
  name     = "web"
  region   = "fra1"
  size     = "s-1vcpu-1gb"
  image    = "debian-12-x64"
  ipv6     = true
  tags     = ["web"]
  vpc_uuid = digitalocean_vpc.lab.id
}

resource "digitalocean_vpc" "lab" {
  name     = "lab"
  region   = "fra1"
  ip_range = "10.77.20.0/24"
}

resource "digitalocean_firewall" "web" {
  name        = "web"
  droplet_ids = [digitalocean_droplet.web.id]

  inbound_rule {
    protocol         = "tcp"
    port_range       = "22"
    source_addresses = [var.admin_cidr]
  }

  inbound_rule {
    protocol         = "tcp"
    port_range       = "443"
    source_addresses = ["0.0.0.0/0", "::/0"]
  }

  outbound_rule {
    protocol              = "tcp"
    port_range            = "1-65535"
    destination_addresses = ["0.0.0.0/0", "::/0"]
  }
}
