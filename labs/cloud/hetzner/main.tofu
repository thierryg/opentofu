# ARM64 builder with a persistent cache volume.
terraform {
  required_providers {
    hcloud = {
      source  = "hetznercloud/hcloud"
      version = "~> 1.72"
    }
  }
}

# Credential: HCLOUD_TOKEN.
provider "hcloud" {}

variable "ssh_public_key" {
  type = string
}

resource "hcloud_ssh_key" "admin" {
  name       = "admin"
  public_key = var.ssh_public_key
}

resource "hcloud_volume" "cache" {
  name              = "sstate-cache"
  size              = 200
  location          = "fsn1"
  format            = "ext4"
  delete_protection = true
}

resource "hcloud_server" "builder" {
  name        = "builder"
  server_type = "cax41"
  image       = "debian-12"
  location    = "fsn1"
  ssh_keys    = [hcloud_ssh_key.admin.id]
}

resource "hcloud_volume_attachment" "cache" {
  volume_id = hcloud_volume.cache.id
  server_id = hcloud_server.builder.id
  automount = true
}
