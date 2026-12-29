---
id: "09"
title: "State internals"
goal: "Read, protect, and repair state."
part: 2
day: 2
duration: {lecture: 50, lab: 50}
---
<!-- talk -->
## Why state exists

- **Identity**: `libvirt_domain.builder` is the domain with UUID `fe73c9e2-...`
- **Ownership**: an object missing from the configuration but present in state must be destroyed
- **Dependencies**: destroy order survives after the code is deleted
- **Memory**: some attributes can be written but never read back

Losing the state does not delete the infrastructure. It deletes the knowledge that you own it.

---
## Structure

```mermaid D09.1 State file schema, format version 4
classDiagram
  direction LR
  class StateFile {
    +version : 4
    +terraform_version
    +serial
    +lineage
  }
  class Resource {
    +module
    +mode : managed or data
    +type
    +name
    +provider
  }
  class Instance {
    +index_key
    +status : tainted
    +deposed
    +schema_version
    +attributes
    +sensitive_attributes
    +private
    +dependencies
  }
  class Output {
    +value
    +type
    +sensitive
  }
  StateFile "1" *-- "*" Resource
  StateFile "1" *-- "*" Output
  Resource "1" *-- "1..*" Instance
```

---
## One real snapshot

```mermaid D09.2 State snapshot of Lab 09 (object diagram)
classDiagram
  class s["lab09 : StateFile"] {
    version = 4
    serial = 3
    lineage = "7b0f2c1e-..."
  }
  class r1["db : Resource"] {
    type = "random_password"
    provider = "hashicorp/random"
  }
  class i1["db[0] : Instance"] {
    schema_version = 3
    attributes.length = 24
    attributes.result = "PLAINTEXT"
  }
  class r2["host : Resource"] {
    type = "random_pet"
  }
  class i2["host[0] : Instance"] {
    attributes.id = "sound-marmot"
  }
  class out["db_password : Output"] {
    sensitive = true
    value = "PLAINTEXT"
  }
  s *-- r1
  s *-- r2
  s *-- out
  r1 *-- i1
  r2 *-- i2
```

---
<!-- talk -->
## Sensitive is not secret

![I09 Annotated state file](assets/i09-state.svg)

`sensitive = true` changes what the terminal shows. The state still holds the value in plaintext.

::: notes
Anyone who can read the state can read every generated password, private key, and token in it. Treat read access to state as read access to production secrets. Two independent answers exist: encrypt the state (Module 16), and keep secrets out of it (Module 17). Use both.
:::

---
## Serial and lineage

```mermaid D09.3 How a push is accepted or refused
sequenceDiagram
  autonumber
  participant U as Engineer
  participant T as tofu state push
  participant B as Backend
  U->>T: new.json
  T->>B: Read current state
  B-->>T: lineage L, serial 42
  alt Different lineage
    T-->>U: Refused, unrelated state
  else Serial lower than 42
    T-->>U: Refused, a newer state exists
  else Same serial, different content
    T-->>U: Refused, conflict
  else Serial higher
    T->>B: Write
  end
```

`-force` skips both checks. After it, no guard is left.

---
## State commands

| Command | Effect | Prefer instead |
|---|---|---|
| `state list`, `state show` | Read | |
| `state mv` | Rename an address | A `moved` block |
| `state rm` | Forget an object | A `removed` block |
| `import` | Adopt an object | An `import` block |
| `state pull`, `state push` | Raw access | Only for recovery |

Blocks are reviewed, planned, and repeated in every environment. Commands happen once, on one workstation, and leave no trace in Git.

---
## Schema versions

- Each instance records the `schema_version` of the provider that wrote it.
- A newer provider upgrades the data on read (`UpgradeResourceState`).
- An **older** provider refuses newer data: `Resource instance managed by newer provider version`.

A provider upgrade is a one-way door once you apply. Keep the previous state version before you upgrade.

---
## Recovery

```mermaid D09.4 Recovery decision tree
flowchart LR
  P["State problem"] --> Q1{"errored.tfstate<br/>present?"}
  Q1 -- yes --> A["state push errored.tfstate"]
  Q1 -- no --> Q2{"Backend keeps<br/>old versions?"}
  Q2 -- yes --> B["Restore the last good one<br/>raise the serial, push"]
  Q2 -- no --> Q3{"Backup or<br/>plan file?"}
  Q3 -- yes --> C["Extract state, push"]
  Q3 -- no --> D["Rebuild with import blocks"]
  A --> V["plan must show no change"]
  B --> V
  C --> V
  D --> V
```

::: notes
OpenTofu writes `errored.tfstate` in the working directory when an apply worked but the backend refused the new state. In a CI job, that file disappears with the runner. Upload it as a protected artifact when the apply step fails.

After any recovery, run a plan and account for every line. Objects created after the restored version are orphans: find them in the API and import them.
:::

---
## Rebuilding by import has limits

In Lab 09, `random_password` can be imported from its value. `random_pet` cannot be imported at all.

- Import support is a provider feature, one resource type at a time.
- Write-only and unreadable attributes come back empty.
- A backup is cheaper than any reconstruction.

> **Pitfall.** Editing state by hand without raising `serial`. The backend refuses it, or worse, a cached copy with the old serial wins later.

---
## Lab 09: read, lose, rebuild

1. Extract the "sensitive" password from the state with `jq`.
2. Push a state with an old serial, then one with another lineage. Read both errors.
3. Delete the state and rebuild it with `import`.
4. Find the resource that cannot be imported and restore it from a backup.

```bash
jq -r '.resources[] | select(.type == "random_password")
       | .instances[0].attributes.result' terraform.tfstate
```

Verify: `labs/lab-09/verify.sh`

::: notes
### Review questions

1. Two teams copied the same project directory, including its state. What do lineage and serial tell you?
2. Why does destroy order need data from the state?
3. Who in your organization can read production state today?

### References

- [State](https://opentofu.org/docs/language/state/)
- [Sensitive data in state](https://opentofu.org/docs/language/state/sensitive-data/)
:::
