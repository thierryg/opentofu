---
id: "12"
title: "Import, refactoring, and state surgery"
goal: "Adopt and reorganize live infrastructure without any destructive action."
part: 3
day: 3
duration: {lecture: 35, lab: 60}
---
<!-- talk -->
## The acceptance rule

> A refactoring plan contains **no create, no update, and no destroy**.

```bash
tofu show -json p.tfplan | jq '[.resource_changes[].change.actions[]
  | select(. == "create" or . == "delete" or . == "update")] | length'
```

The result must be `0`. Put this check in the pipeline for every change labeled "refactoring".

---
## Three blocks

| Block | Meaning | Since |
|---|---|---|
| `import` | This object already exists. Adopt it | 1.6, `for_each` in 1.7 |
| `moved` | The same object has a new address | 1.6 |
| `removed` | Stop managing this object | 1.7 |

They are code: reviewed, planned, and applied the same way in every environment.

---
## Adopt an existing object

```hcl
import {
  for_each = {
    builder = "4b1f0e7c-0a5e-4ad7-9c43-2f3e1f6b7a10"
    hil     = "9d3c2b1a-77aa-4c0e-8a55-0d0c1e2f3a4b"
  }
  to = libvirt_domain.vm[each.key]
  id = each.value
}
```

- Bulk import uses `for_each` on the block.
- `identity = { ... }` replaces the string `id` for resource types that support it.
- `tofu plan -generate-config-out=generated.tofu` writes a first draft of the resource. It is experimental and needs cleaning.

---
## Brownfield adoption

```mermaid D12.1 From hand-made infrastructure to managed infrastructure
flowchart LR
  A["Inventory<br/>from the API"] --> B["Write import blocks"]
  B --> C["Generate or write<br/>configuration"]
  C --> D{"Plan shows only<br/>imports?"}
  D -- "no" --> E["Change the code<br/>to match reality"]
  E --> D
  D -- "yes" --> F["Apply"]
  F --> G["Improve in later<br/>small changes"]
```

Match reality first and improve later. Mixing both hides a real change among expected ones.

---
## Move into a module

```mermaid D12.3 Addresses before and after the refactoring (object diagram)
classDiagram
  direction LR
  class a1["vm_builder : Before"] {
    address = terraform_data.vm_builder
    id = 5f0c...
  }
  class a2["vm : After"] {
    address = module.node["builder"].terraform_data.vm
    id = 5f0c...
  }
  class n1["net : Before"] {
    address = terraform_data.net
    state = compute
  }
  class n2["net : After"] {
    address = terraform_data.net
    state = network
  }
  a1 --> a2 : moved
  n1 --> n2 : removed + import
```

```hcl include=labs/lab-12/solution/compute/main.tofu block='moved'
```

---
## Split a state

```mermaid D12.2 Moving one object to another state without touching it
sequenceDiagram
  autonumber
  participant E as Engineer
  participant N as Network state
  participant C as Compute state
  participant A as Target API
  E->>N: import block, plan
  N->>A: Read object
  E->>N: Apply, now tracked twice
  E->>C: removed block with destroy = false, plan
  E->>C: Apply, forget only
  E->>N: Plan shows no change
  E->>C: Plan shows no change
```

Import first, forget second. In the other order, a failure in between leaves an object that nobody tracks.

---
## The network leaves the compute state

```hcl include=labs/lab-12/solution/compute/main.tofu block='removed'
```

Freeze both pipelines during the split. While two states track one object, either one can change it.

---
## When you still need commands

- `tofu state replace-provider OLD NEW`: a provider moved to another namespace.
- `tofu state mv -state-out`: works on local files only. Prefer import and removed blocks.
- Always `tofu state pull > backup.json` first.

> **Pitfall.** Deleting `moved` blocks before every consumer has applied them. For the last consumer, the refactoring becomes a destroy and a create.

---
## Lab 12: refactor a brownfield

1. Import the existing network into its own state.
2. Move both nodes into a module.
3. Forget the network in the compute state.
4. Prove that identities did not change and that both plans are empty.

Verify: `labs/lab-12/verify.sh`

::: notes
The verification uses `terraform_data`, so it runs anywhere. As an extension, repeat the exercise with a libvirt network that you create by hand with `virsh`.

### Review questions

1. An imported object shows an update in the plan. Do you change the code or accept the update?
2. Why must both pipelines be frozen during a state split?
3. What happens if two `moved` blocks target the same address?

### References

- [Import](https://opentofu.org/docs/language/import/)
- [Refactoring](https://opentofu.org/docs/language/modules/develop/refactoring/)
- [Removing resources](https://opentofu.org/docs/language/resources/syntax/#removing-resources)
:::
