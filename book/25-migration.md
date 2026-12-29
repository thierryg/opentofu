---
id: "25"
title: "Migrating from Terraform"
goal: "Plan a controlled migration with a defined rollback point."
part: 5
day: 5
duration: {lecture: 20, lab: 20}
---
## Can you migrate now?

```mermaid D25.1 Migration decision
flowchart LR
  A{"Stacks or HCP-only<br/>features?"} -- yes --> R["Redesign first"]
  A -- no --> C{"Syntax OpenTofu<br/>does not support?"}
  C -- yes --> F["Isolate it in .tf,<br/>write a .tofu variant"]
  C -- no --> T["Test on a copy<br/>of the state"]
  F --> T
  T --> G{"Plan empty?"}
  G -- yes --> E["Migrate"]
  G -- "no, explain<br/>every line" --> T
```

---
## Compatibility review

- **Version** that wrote the state, and features used since 1.6
- **Providers**: present in the OpenTofu registry, with the same version
- **Backend**: `cloud` and `remote` need a plan of their own
- **Tooling**: wrappers, linters, editors, and scripts that call `terraform`
- **People**: one date after which nobody runs the old binary

---
## Cutover and rollback

```mermaid D25.2 Migration sequence with a rollback window
sequenceDiagram
  autonumber
  participant E as Engineer
  participant S as State
  participant O as OpenTofu
  participant F as Terraform
  E->>E: Freeze the pipeline
  E->>S: Back up state and lock file
  E->>O: init, plan
  O-->>E: No changes
  E->>O: apply, records the new version
  Note over E,F: Rollback window opens
  opt Rollback
    E->>S: Restore the lock file
    E->>F: init, plan
    F-->>E: No changes
  end
  E->>O: Enable encryption or new syntax
  Note over E,F: Rollback window closed
```

---
## Two registries

- `hashicorp/random` resolves to `registry.terraform.io` in one tool and `registry.opentofu.org` in the other.
- `tofu init` adds its own entries to the lock file.
- State written by Terraform names the old registry host. OpenTofu maps the default host during the migration.
- Fully written addresses, such as `registry.terraform.io/hashicorp/random`, are **not** rewritten. Shorten them first.

---
<!-- talk -->
## Points of no return

| Step | Terraform can still read it |
|---|---|
| `tofu init`, `tofu plan` | Yes |
| `tofu apply` without new features | Usually. Test it with your version |
| `.tofu` files next to `.tf` | Yes, it ignores them |
| `language` block in a `.tf` file | **No** |
| Encrypted state | **No** |

> **Pitfall.** Adopting new syntax during the migration. Migrate first, watch for two weeks, then modernize.

---
## Support both tools in one module

```text
versions.tf      # read by Terraform, ignored by OpenTofu
versions.tofu    # read by OpenTofu, ignored by Terraform
main.tf          # shared code
```

OpenTofu skips `versions.tf` because `versions.tofu` has the same base name. Test both variants in CI, or the unused one will rot.

---
## A fleet of stacks

1. Start with a stack that is real but harmless.
2. Migrate leaves of the dependency graph before the roots.
3. Move in batches of similar stacks, each with one owner.
4. Track: planned, migrated, encrypted, old binary removed.
5. Remove the old binary from runner images last.

---
## Lab 25: there and back again

1. Deploy a small stack with Terraform 1.5.7.
2. Plan and apply with OpenTofu. Nothing may change.
3. Roll back to Terraform.
4. Migrate again and enable encryption. Confirm that Terraform now fails.

Verify: `labs/lab-25/verify.sh`

::: notes
The lab uses Terraform 1.5.7, the last release under MPL 2.0. Newer versions can write state that OpenTofu does not read. Repeat the exercise with the version that you run in production, on a copy of the state.

### Review questions

1. Which step closes your rollback window, and who approves it?
2. A provider exists only in the Terraform registry. What are your options?
3. Why do you migrate the leaves first?

### References

- [Migration guide](https://opentofu.org/docs/intro/migration/)
:::
