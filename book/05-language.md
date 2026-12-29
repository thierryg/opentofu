---
id: "05"
title: "HCL and the OpenTofu language"
goal: "Write idiomatic configuration and know how files are merged."
part: 1
day: 1
duration: {lecture: 45, lab: 50}
---
## HCL is a syntax, OpenTofu is a language

- **HCL** defines how to write: blocks, arguments, expressions, templates.
- **OpenTofu** defines what it means: `resource`, `variable`, `lifecycle`.
- Packer and Nomad use the same syntax with other block types.

```hcl
block_type "label_one" "label_two" {
  argument = "value"

  nested_block {
    enabled = true
  }
}
```

::: notes
HCL version 2 arrived with Terraform 0.12 in 2019. Version 1 allowed expressions only inside `"${...}"` strings, so old examples contain `"${var.name}"` where `var.name` is enough. `tofu fmt` does not remove these, but linters do.
:::

---
## Why not YAML?

| | HCL | YAML | JSON | TOML |
|---|---|---|---|---|
| Comments | Yes | Yes | No | Yes |
| Expressions and references | Yes | Only with templates | No | No |
| Implicit typing surprises | Few | Yes, `no` can mean false | No | No |
| Machine generation | Through `.tf.json` | Easy | Easy | Easy |

Every configuration has a JSON equivalent: `main.tofu.json` is valid input for generated code.

---
## Lexical details worth knowing

- Comments: `#`, `//`, and `/* */`. The idiomatic form is `#`.
- Strings use double quotes. `$${` and `%%{` escape template markers.
- Heredoc `<<-EOT` removes common indentation. `<<EOT` keeps it.
- Trim markers `~` remove whitespace around template directives.

```hcl
locals {
  hosts = <<-EOT
    %{for name in ["builder", "hil"]~}
    ${name}.lab.internal
    %{endfor~}
  EOT
}
```

---
## Block types

```mermaid D05.1 Language block model
classDiagram
  class Module {
    +files *.tofu, *.tf
  }
  class Variable {
    +type
    +default
    +validation
    +sensitive
    +ephemeral
  }
  class Local {
    +expression
  }
  class Resource {
    +type
    +name
    +lifecycle
  }
  class DataSource
  class EphemeralResource
  class Output {
    +value
    +precondition
  }
  class ModuleCall {
    +source
    +version
  }
  class Provider {
    +alias
    +for_each
  }
  Module *-- Variable
  Module *-- Local
  Module *-- Resource
  Module *-- DataSource
  Module *-- EphemeralResource
  Module *-- Output
  Module *-- ModuleCall
  Module *-- Provider
  ModuleCall --> Module : instantiates
  Resource --> Provider : uses
```

---
## How files become one module

1. OpenTofu reads every `.tofu`, `.tf`, and JSON variant in **one directory**.
2. If `main.tofu` and `main.tf` both exist, only `main.tofu` is used.
3. `override.tofu` and `*_override.tofu` are merged last and replace arguments.
4. Order inside and between files has no meaning.

```text
project/
  main.tofu         resources
  variables.tofu    inputs
  outputs.tofu      results
  versions.tofu     language and provider requirements
```

::: notes
File names are a convention, except for override files. Reserve overrides for generated or temporary changes, such as a local backend during development. A permanent override hides the real configuration from the reader.
:::

---
## Declare compatibility

```hcl include=modules/kvm-node/versions.tofu
```

> **Pitfall.** The `language` block needs OpenTofu 1.12 or later. A module that supports older releases must keep `required_version` in a `terraform` block.

---
## Variables

- `type`: always set it. `any` disables most checks.
- `validation`: several blocks, and they can refer to other variables
- `sensitive`: hides the value in output, but it still reaches the state
- `ephemeral`: never written to state or plan
- `nullable = false`: a null argument uses the default instead

```hcl include=labs/lab-05/solution/main.tofu block='variable "memory_budget_mib"'
```

---
## Where a value comes from

```mermaid D05.2 Variable precedence, from weakest to strongest
flowchart LR
  A["default"] --> B["TF_VAR_name"]
  B --> C["terraform.tfvars"]
  C --> D["terraform.tfvars.json"]
  D --> E["*.auto.tfvars<br/>alphabetical"]
  E --> F["-var and -var-file<br/>last one wins"]
```

::: notes
The surprise is that a `terraform.tfvars` file overrides `TF_VAR_name`. A pipeline that sets variables through the environment can be silently overridden by a file somebody committed. For values that must win, use `-var-file`.
:::

---
## When expressions are evaluated

```mermaid D05.3 Evaluation phases
sequenceDiagram
  autonumber
  participant C as Configuration
  participant I as init
  participant P as plan
  participant A as apply
  C->>I: Variables and locals without references to resources
  I->>I: module source and version, backend, encryption
  C->>P: All variables, locals, data sources
  P->>P: Resource arguments, unknown values allowed
  P->>A: Saved plan with unknown markers
  A->>A: Replace unknowns with real values
  A->>A: Evaluate outputs and postconditions
```

**Early evaluation** (1.8) allows variables and locals in `backend`, `encryption`, and module `source`. They cannot depend on resources or data sources.

---
## Three kinds of custom checks

| | Evaluated | On failure | Use for |
|---|---|---|---|
| `validation` | Before planning | Error | Bad input |
| `precondition` | Before the object changes | Error, blocks it | Assumptions |
| `postcondition` | After the object changes | Error, blocks dependents | Guarantees |
| `check` block | At the end | **Warning** only | Health of the whole system |

---
## Lab 05: a typed topology

1. Describe three virtual machines as a map of objects with optional attributes.
2. Reject duplicate addresses and addresses outside the subnet.
3. Stop the plan when the topology exceeds the memory budget.
4. Catch a node that would take the gateway address.

```hcl include=labs/lab-05/solution/main.tofu block='resource "terraform_data" "node"'
```

Verify: `labs/lab-05/verify.sh`

::: notes
### Review questions

1. A module has `network.tf` and `network.tofu`. Which one does each tool read?
2. A `check` block fails in CI. Does the job fail?
3. Why can a backend block use `var.environment` but not `terraform_data.x.id`?

### References

- [Language settings](https://opentofu.org/docs/language/settings/)
- [Input variables](https://opentofu.org/docs/language/values/variables/)
- [Style conventions](https://opentofu.org/docs/language/syntax/style/)
:::
