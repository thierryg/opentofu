# Managed Kubernetes cluster on OVHcloud Public Cloud.
terraform {
  required_providers {
    ovh = {
      source  = "ovh/ovh"
      version = "~> 2.27"
    }
  }
}

# Credentials: OVH_CLIENT_ID and OVH_CLIENT_SECRET (OAuth2 service account).
provider "ovh" {
  endpoint = "ovh-eu"
}

variable "project_id" {
  type = string
}

resource "ovh_cloud_project_kube" "lab" {
  service_name = var.project_id
  name         = "lab"
  region       = "GRA11"
}

resource "ovh_cloud_project_kube_nodepool" "default" {
  service_name  = var.project_id
  kube_id       = ovh_cloud_project_kube.lab.id
  name          = "default"
  flavor_name   = "b3-8"
  desired_nodes = 2
  min_nodes     = 1
  max_nodes     = 3
  autoscale     = true
}
