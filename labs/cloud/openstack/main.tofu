# Instance on a private OpenStack network.
terraform {
  required_providers {
    openstack = {
      source  = "terraform-provider-openstack/openstack"
      version = "~> 3.6"
    }
  }
}

# Credentials: OS_CLOUD and clouds.yaml, or an application credential.
provider "openstack" {}

variable "image_id" {
  type = string
}

resource "openstack_networking_network_v2" "lab" {
  name = "lab"
}

resource "openstack_networking_subnet_v2" "lab" {
  name       = "lab"
  network_id = openstack_networking_network_v2.lab.id
  cidr       = "10.77.30.0/24"
}

resource "openstack_compute_instance_v2" "builder" {
  name        = "builder"
  flavor_name = "m1.large"
  image_id    = var.image_id

  network {
    uuid = openstack_networking_network_v2.lab.id
  }

  depends_on = [openstack_networking_subnet_v2.lab]
}
