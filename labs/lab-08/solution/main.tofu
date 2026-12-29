language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

variable "boards" {
  type    = set(string)
  default = ["imx8mp", "stm32mp1", "visionfive2"]
}

variable "environment" {
  type    = string
  default = "development"

  validation {
    condition     = contains(["development", "production"], var.environment)
    error_message = "The environment must be development or production."
  }
}

# Addresses depend on the key.
resource "terraform_data" "board" {
  for_each         = var.boards
  input            = each.key
  triggers_replace = each.key
}

resource "terraform_data" "database" {
  input            = "artifacts"
  triggers_replace = var.environment

  lifecycle {
    prevent_destroy = var.environment == "production"
  }
}

resource "terraform_data" "sstate_cache" {
  input = "keep me"

  lifecycle {
    destroy = false
  }
}

resource "terraform_data" "debug_shell" {
  input = "development only"

  lifecycle {
    enabled = var.environment == "development"
  }
}
