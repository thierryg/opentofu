# Private VM without a public address.
terraform {
  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
  }
}

variable "project" {
  type = string
}

provider "google" {
  project = var.project
  region  = "europe-west9"
}

resource "google_compute_network" "lab" {
  name                    = "lab"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "lab" {
  name                     = "lab"
  network                  = google_compute_network.lab.id
  ip_cidr_range            = "10.77.10.0/24"
  private_ip_google_access = true
}

resource "google_compute_instance" "builder" {
  name         = "builder"
  machine_type = "e2-standard-4"
  zone         = "europe-west9-b"

  boot_disk {
    initialize_params {
      image = "debian-cloud/debian-12"
      size  = 50
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.lab.id
  }

  metadata = { enable-oslogin = "TRUE" }

  shielded_instance_config {
    enable_secure_boot = true
  }
}
