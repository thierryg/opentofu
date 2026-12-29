language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

terraform {
  required_providers {
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
  }
}

resource "random_id" "board" {
  byte_length = 4
}
