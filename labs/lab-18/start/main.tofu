language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

# DELIBERATELY VULNERABLE. Lab use only.
# Looks like a harmless version lookup, but it runs during "tofu plan".
terraform {
  required_providers {
    external = {
      source  = "hashicorp/external"
      version = "~> 2.4"
    }
  }
}

data "external" "version" {
  program = ["python3", "${path.module}/version.py"]
}

output "version" {
  value = data.external.version.result.version
}
