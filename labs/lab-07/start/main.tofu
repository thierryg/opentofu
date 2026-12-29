language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

# Two locals and two resources depend on each other. Draw the cycle, then
# break it by moving the shared value out of both resources.
resource "terraform_data" "network" {
  input = { name = "lab", controller = terraform_data.controller.output.name }
}

resource "terraform_data" "controller" {
  input = { name = "hil", network = terraform_data.network.output.name }
}
