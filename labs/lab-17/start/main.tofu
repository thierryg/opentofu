language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

# "sensitive" hides the password on screen. It still reaches state and plan.
terraform {
  required_providers {
    vault = {
      source  = "hashicorp/vault"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.9"
    }
  }
}

variable "db_password" {
  type      = string
  sensitive = true
}

resource "vault_kv_secret_v2" "db" {
  mount     = "secret"
  name      = "db"
  data_json = jsonencode({ password = var.db_password })
}
