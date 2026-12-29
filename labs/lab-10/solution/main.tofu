language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

variable "hold_seconds" {
  type        = number
  description = "How long the apply holds the state lock."
  default     = 0
}

resource "terraform_data" "work" {
  input            = "shared"
  triggers_replace = var.hold_seconds

  provisioner "local-exec" {
    command = "sleep ${var.hold_seconds}"
  }
}
