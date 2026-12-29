language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

# This configuration cannot be planned. Find out why, then fix it.
resource "terraform_data" "network" {
  for_each = toset(["build", "hil"])
  input    = "net-${each.key}"
}

# The keys come from "id", which is unknown until apply.
resource "terraform_data" "firewall" {
  for_each = toset([for n in terraform_data.network : n.id])
  input    = each.value
}
