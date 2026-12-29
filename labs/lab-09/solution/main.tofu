language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

terraform {
  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }
}

resource "random_password" "db" {
  length = 24
}

resource "random_pet" "host" {
  length = 2
}

output "db_password" {
  value     = random_password.db.result
  sensitive = true
}

output "host" {
  value = random_pet.host.id
}
