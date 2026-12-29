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
  length  = 24
  special = false # JSON escapes <, >, and &, which would hide the value from grep.
}
