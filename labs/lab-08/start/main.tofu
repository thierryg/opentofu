language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

variable "boards" {
  type    = list(string)
  default = ["imx8mp", "stm32mp1", "visionfive2"]
}

# Addresses depend on the position in the list.
resource "terraform_data" "board" {
  count            = length(var.boards)
  input            = var.boards[count.index]
  triggers_replace = var.boards[count.index]
}
