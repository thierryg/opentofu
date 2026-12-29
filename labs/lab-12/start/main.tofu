language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

# Brownfield: one flat configuration that owns the network and the nodes.
resource "terraform_data" "net" {
  input = "lab"
}

resource "terraform_data" "vm_builder" {
  input = "builder"
}

resource "terraform_data" "vm_hil" {
  input = "hil"
}
