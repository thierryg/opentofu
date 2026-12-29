# DNS record in an existing zone.
terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5.30"
    }
  }
}

# Credential: CLOUDFLARE_API_TOKEN, limited to DNS edit on one zone.
provider "cloudflare" {}

variable "zone_id" {
  type = string
}

resource "cloudflare_dns_record" "forge" {
  zone_id = var.zone_id
  name    = "forge.example.com"
  type    = "A"
  content = "192.0.2.10"
  ttl     = 300
  proxied = false
}
