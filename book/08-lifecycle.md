---
id: "08"
title: "Lifecycle and meta-arguments"
goal: "Control how objects are created, replaced, and removed."
part: 2
day: 2
duration: {lecture: 40, lab: 50}
---
## Life of a resource instance

```mermaid D08.1 Resource instance states
stateDiagram-v2
  direction LR
  [*] --> Absent
  Absent --> Planned: plan create
  Planned --> Managed: apply succeeds
  Planned --> Tainted: create fails after the object exists
  Tainted --> Managed: replaced on next apply
  Absent --> Managed: import
  Managed --> Drifted: external change
  Drifted --> Managed: reconcile
  Managed --> Absent: destroy
  Managed --> Forgotten: forget
  Forgotten --> Managed: import
```

::: notes
- An update in place keeps the instance in the Managed state and is not drawn.
- **Reconcile**: a normal apply reverts the external change. A refresh-only apply accepts it into state.
- **Forget**: a `removed` block or `destroy = false` drops the object from state and leaves it running.
:::

---
## One, many, or none

| Meta-argument | Address | Use for |
|---|---|---|
| `count` | `x[0]`, `x[1]` | Identical copies |
| `for_each` | `x["builder"]` | Objects with an identity |
| `lifecycle { enabled }` | `x` or null | Zero or one |

```hcl include=labs/lab-08/solution/main.tofu block='resource "terraform_data" "debug_shell"'
```

::: notes
Before 1.11, `count = var.enabled ? 1 : 0` was the usual pattern, and every reference needed `[0]`. `enabled` keeps the plain address, and OpenTofu moves the existing instance automatically when you migrate from `count`.
:::

---
<!-- talk -->
## Index shift

```mermaid D08.2 Removing the middle element: count compared with for_each (object diagram)
classDiagram
  class c0["board[0] : Before"] {
    input = "imx8mp"
  }
  class c1["board[1] : Before"] {
    input = "stm32mp1"
  }
  class c2["board[2] : Before"] {
    input = "visionfive2"
  }
  class d0["board[0] : After"] {
    input = "imx8mp"
    action = no-op
  }
  class d1["board[1] : After"] {
    input = "visionfive2"
    action = replace
  }
  class d2["board[2] : After"] {
    action = delete
  }
  class k["board['stm32mp1'] : for_each"] {
    action = delete
    others = no-op
  }
  c0 --> d0
  c1 --> d1
  c2 --> d2
  c1 ..> k : same edit with keys
```

With `count`, removing one board out of three touches **two** resources. With `for_each`, it touches **one**.

---
## Create before destroy

```mermaid D08.3 Replacement with create_before_destroy
sequenceDiagram
  autonumber
  participant T as tofu
  participant N as New object
  participant D as Dependent
  participant O as Old object
  T->>N: Create
  N-->>T: New ID
  T->>D: Update reference to the new ID
  D-->>T: Done
  T->>O: Destroy the deposed object
  Note over T,O: If this step fails, the old object stays in state as "deposed"
```

- The setting spreads to every resource that this one depends on.
- Both objects exist for a while, so **unique names collide**. Use a generated name or a prefix.

---
## Protect what you cannot rebuild

```hcl include=labs/lab-08/solution/main.tofu block='resource "terraform_data" "database"'
```

Since 1.12, `prevent_destroy` accepts an expression, so one module can protect production and release development.

> `prevent_destroy` lives in configuration. If someone deletes the whole block, the protection disappears with it. Back it up with a policy (Module 19).

---
## Forget instead of destroy

```hcl include=labs/lab-08/solution/main.tofu block='resource "terraform_data" "sstate_cache"'
```

- `destroy = false` removes the object from state and keeps it running.
- The setting is stored in the state, so deleting the block also forgets the object.
- It accepts only a constant.
- `prevent_destroy` has no effect when `destroy = false` is set.

::: notes
> **Pitfall.** `tofu destroy` exits with status 1 when it leaves forgotten objects behind, even though nothing went wrong. Automation must accept that code or pass `-suppress-forget-errors`.
:::

---
## Ignore, trigger, and store

- `ignore_changes = [tags]`: another process owns this attribute.
- `replace_triggered_by = [x.id]`: replace when something else changes.
- `terraform_data`: a resource with no real object, for values and triggers.

`ignore_changes = all` turns a resource into "create once". That is a sign that OpenTofu should not own the object.

---
## Provisioners are the last resort

| Instead of | Use |
|---|---|
| `remote-exec` that installs packages | A prepared image or cloud-init |
| `local-exec` that calls an API | A provider, or a custom one (M14) |
| `file` that copies configuration | cloud-init, or Ansible after apply (M23) |

The plan cannot predict a provisioner, a failed one taints the resource, and it runs only at creation.

---
## Lab 08: stable addresses and protection

1. Remove the middle board from the `count` version and count the actions.
2. Repeat with `for_each`.
3. Deploy as production and try to destroy.
4. Deploy as development, destroy, and explain the exit code.

Verify: `labs/lab-08/verify.sh`

::: notes
### Review questions

1. You need to move from `count` to `for_each` without replacing anything. Which block helps you?
2. Why can `create_before_destroy` fail on a virtual machine with a static MAC address?
3. When is "forget" safer than "destroy", and what do you owe the next engineer?

### References

- [Resource behavior and lifecycle](https://opentofu.org/docs/language/resources/behavior/)
- [The enabled meta-argument](https://opentofu.org/docs/language/meta-arguments/enabled/)
:::
