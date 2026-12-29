language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

variable "release" {
  type        = string
  description = "Release label stored in the resource."
  default     = "2026.12"
}

resource "terraform_data" "release" {
  input = var.release
}

output "release" {
  value = terraform_data.release.output
}
