language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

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

variable "password_version" {
  type        = number
  description = "Increase it to generate and store a new password."
  default     = 1
}

# Exists only in memory, during one plan or apply.
ephemeral "random_password" "db" {
  length  = 32
  special = false # JSON escapes <, >, and &, which would hide the value from grep.
}

# "data_json_wo" is write-only: OpenTofu sends it and never records it.
resource "vault_kv_secret_v2" "db" {
  mount                = "secret"
  name                 = "db"
  data_json_wo         = jsonencode({ password = ephemeral.random_password.db.result })
  data_json_wo_version = var.password_version
}
