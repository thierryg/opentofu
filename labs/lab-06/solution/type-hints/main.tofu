language {
  compatible_with {
    opentofu = ">= 1.13.0"
  }
}

# Fix 2: when the shape of an unknown document is documented, state it.
resource "terraform_data" "controller" {
  input = jsonencode({ console = "tcp://hil:4001", spare = null })
}

locals {
  # Unknown during the first plan: type and nullness are both unknown.
  raw = jsondecode(terraform_data.controller.output)

  # The type is now known, and the console URL is promised to be non-null.
  doc     = convert(local.raw, object({ console = string, spare = optional(string) }))
  console = assumestringprefix(assumenotnull(local.doc.console), "tcp://")
}

# Plannable, because "local.console != null" is known to be true.
resource "terraform_data" "monitor" {
  count = local.console != null ? 1 : 0
  input = local.console
}

output "console_is_tcp" {
  value = startswith(local.console, "tcp://")
}
