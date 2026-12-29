---
id: "06"
title: "Types, expressions, functions, and unknown values"
goal: "Predict what the planner knows, and when it knows it."
part: 1
day: 1
duration: {lecture: 40, lab: 50}
---
## The type system

```mermaid D06.1 Type hierarchy
classDiagram
  class Type
  class Primitive
  class Collection {
    one element type
  }
  class Structural {
    one type per element
  }
  class string
  class number
  class bool
  class list["list(T)"]
  class set["set(T)"]
  class map["map(T)"]
  class object["object({a = T1, b = T2})"]
  class tuple["tuple([T1, T2])"]
  Type <|-- Primitive
  Type <|-- Collection
  Type <|-- Structural
  Primitive <|-- string
  Primitive <|-- number
  Primitive <|-- bool
  Collection <|-- list
  Collection <|-- set
  Collection <|-- map
  Structural <|-- object
  Structural <|-- tuple
```

---
## Conversions that bite

- `[1, "a"]` is a tuple. As `list(string)` it becomes `["1", "a"]`.
- An object converted to a narrower `object` type **silently drops** extra attributes.
- `null` means "not set". The provider or `nullable` decides what happens next.
- `optional(number, 1024)` fills a default when the caller omits the attribute.

::: notes
Silent dropping is the source of a common support question: a caller misspells an optional attribute, `memmory_mib = 8192`, and gets the default. The type constraint cannot report it. A validation that compares the result with an expected range can.
:::

---
## Expressions

```hcl
locals {
  nodes = {
    builder = { arch = "arm64", mem = 8192 }
    hil     = { arch = "x86_64", mem = 1024 }
  }

  names   = keys(local.nodes)                                   # list
  large   = [for name, n in local.nodes : name if n.mem > 2048] # filter
  by_arch = { for name, n in local.nodes : n.arch => name... }  # group
  memory  = sum(values(local.nodes)[*].mem)                     # splat
  profile = local.memory > 8192 ? "large" : "small"             # conditional
}
```

::: notes
Operator precedence, from strongest to weakest: unary `!` and `-`; then `*`, `/`, `%`; then `+`, `-`; then `>`, `>=`, `<`, `<=`; then `==`, `!=`; then `&&`; then `||`; then the conditional. Use parentheses as soon as `&&` and `||` appear together.

A `dynamic` block generates nested blocks from a collection. Use it only when the number of blocks depends on input. A static block is easier to read.
:::

---
## Generate nested blocks with `dynamic`

```hcl
locals {
  open_ports = { ssh = 22, tftp = 69 }
}

resource "scaleway_instance_security_group" "hil" {
  dynamic "inbound_rule" {
    for_each = local.open_ports
    content {
      action = "accept"
      port   = inbound_rule.value
    }
  }
}
```

- The iterator has the name of the block. `iterator = rule` renames it.
- Use `dynamic` for nested **blocks** only. For an attribute that takes a list, use a `for` expression.
- Two nested levels are a sign that the module needs a simpler interface.

---
<!-- talk -->
## Five kinds of values

| Value | Meaning | Visible in the plan as |
|---|---|---|
| Known | Decided now | The value |
| Unknown | Decided during apply | `(known after apply)` |
| Null | Not set | Omitted or `null` |
| Sensitive | Known, but masked | `(sensitive value)` |
| Ephemeral | Exists only in memory | Never written |

---
## From unknown to known

```mermaid D06.2 Life of a computed value
stateDiagram-v2
  direction LR
  [*] --> Unknown: plan, provider cannot predict
  [*] --> Predicted: plan, provider can predict
  Unknown --> Refined: type or prefix is promised
  Refined --> Known: apply
  Unknown --> Known: apply
  Predicted --> Known: apply, must be equal
  Predicted --> Failure: apply, value differs
  Refined --> Failure: promise broken
  Known --> [*]
```

---
## How marks spread

```mermaid D06.3 Propagation of unknown, sensitive, and ephemeral marks
flowchart LR
  A["Input value"] --> F["Expression"]
  B["Other inputs"] --> F
  F --> Q{"Any input is..."}
  Q -- unknown --> U["Result unknown"]
  Q -- sensitive --> S["Result sensitive"]
  Q -- ephemeral --> E["Result ephemeral"]
  S --> N["nonsensitive()<br/>removes the mask"]
  E --> W["Allowed only in write-only arguments,<br/>provider blocks, provisioners,<br/>and ephemeral outputs"]
```

::: notes
Marks spread through every expression. A single sensitive element makes a whole joined string sensitive. `nonsensitive()` is a statement that you have reviewed the value: use it for derived data that reveals nothing, such as a length.
:::

---
<!-- talk -->
## Why `for_each` keys must be known

Instance keys become **addresses** in the state. OpenTofu cannot plan an object whose address it does not know.

```hcl include=labs/lab-06/start/main.tofu block='resource "terraform_data" "firewall"'
```

`Error: Invalid for_each argument`

The fix is almost always to use keys from configuration and keep the unknown data in the values:

```hcl include=labs/lab-06/solution/static-keys/main.tofu block='resource "terraform_data" "firewall"'
```

---
## Type hints for unknown values

`convert` and the `assume...` family (1.13) tell the planner what you know and it does not.

```hcl include=labs/lab-06/solution/type-hints/main.tofu block='locals'
```

With these promises, `local.console != null` is **true during the plan**, so a `count` that depends on it works.

::: notes
| Function | Promise |
|---|---|
| `convert(value, type)` | The value converts to this type |
| `assumenotnull(value)` | The value is not null |
| `assumeequal(actual, expected)` | The value equals `expected`, which becomes the result |
| `assumestringprefix(value, prefix)` | The string starts with `prefix` |

The family also contains functions for the length bounds of lists, sets, and maps.
:::

---
## A promise can be broken

> **Pitfall.** If an `assume...` promise is false, the plan succeeds and the **apply** fails, possibly after other resources have changed.

- Promise only what the API documents.
- Do not use hints to silence an error that you do not understand.
- `assumeequal` returns its second argument, so the sensitivity of the first one is lost.

---
## Functions

| Family | Examples |
|---|---|
| Strings | `format`, `regex`, `replace`, `templatefile`, `trimprefix` |
| Collections | `merge`, `flatten`, `setproduct`, `lookup`, `one` |
| Encoding | `jsonencode`, `yamldecode`, `base64gzip` |
| Network | `cidrhost`, `cidrsubnet`, `cidrcontains` |
| Errors | `try`, `can` |
| From providers | `provider::aws::arn_build(...)` |

Functions are pure, except `timestamp`, `uuid`, and `bcrypt`, which change on every run. Appendix B lists all of them.

---
## Lab 06: repair an unplannable configuration

1. Plan the starting point and read the error.
2. Fix it with static keys.
3. Fix a second case with `convert` and `assume...`.
4. Break the promise and observe where the failure happens.

Verify: `labs/lab-06/verify.sh`

::: notes
### Review questions

1. Why is `toset([for r in aws_instance.x : r.id])` a poor `for_each` argument even after the first apply works?
2. What is the difference between an unknown value and a null value for `coalesce`?
3. Where can an ephemeral value be used?

### References

- [Type constraints](https://opentofu.org/docs/language/expressions/type-constraints/)
- [assume... functions](https://opentofu.org/docs/language/functions/assume_family/)
:::
