language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

# Fix 1: keys come from configuration, unknown data moves to the values.
resource "terraform_data" "network" {
  for_each = toset(["build", "hil"])
  input    = "net-${each.key}"
}

resource "terraform_data" "firewall" {
  for_each = terraform_data.network
  input    = each.value.id
}
