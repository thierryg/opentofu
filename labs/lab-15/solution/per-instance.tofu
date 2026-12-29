language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

variable "boards" {
  type    = set(string)
  default = ["a", "b"]
}

resource "terraform_data" "board" {
  for_each = var.boards
  input    = each.key
}

output "ids" {
  value = { for name, board in terraform_data.board : name => board.id }
}
