language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

# The lab uses local state. A shared pipeline uses a locking backend.
variable "release" {
  type    = string
  default = "r1"
}

resource "terraform_data" "service" {
  input = var.release
}

resource "terraform_data" "artifacts" {
  input            = "keep"
  triggers_replace = var.release == "bad" ? "x" : "y"
}
