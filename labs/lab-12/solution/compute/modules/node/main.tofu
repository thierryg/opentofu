variable "name" {
  type        = string
  description = "Node name."
}

resource "terraform_data" "vm" {
  input = var.name
}
