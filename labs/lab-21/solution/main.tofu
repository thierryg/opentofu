language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

terraform {
  required_providers {
    local = {
      source  = "hashicorp/local"
      version = "~> 2.9"
    }
  }
}

variable "motd" {
  type    = string
  default = "managed by OpenTofu\n"
}

# A file stands in for any object that someone can change out of band.
resource "local_file" "motd" {
  filename        = "${path.root}/motd"
  content         = var.motd
  file_permission = "0644"
}
