language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

variable "generation" {
  type    = number
  default = 1
}

resource "terraform_data" "cache" {
  input            = "sstate"
  triggers_replace = var.generation
}
