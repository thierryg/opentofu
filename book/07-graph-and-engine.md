---
id: "07"
title: "Resource graph and plan/apply engine"
goal: "Reason about order, parallelism, and failure."
part: 2
day: 2
duration: {lecture: 60, lab: 40}
---
<!-- talk -->
## Plan: predict and save

```mermaid D07.1 Sequence of a saved plan
sequenceDiagram
  autonumber
  participant E as Engineer
  participant T as tofu core
  participant B as State backend
  participant P as Provider process
  participant A as Target API
  E->>T: tofu plan -out=p.tfplan
  T->>B: Lock and read state
  B-->>T: Prior state (serial N)
  T->>P: GetProviderSchema, ConfigureProvider
  loop Each managed resource
    T->>P: ReadResource(prior state)
    P->>A: GET object
    A-->>P: Actual attributes
    P-->>T: Refreshed state
    T->>P: PlanResourceChange(prior, proposed)
    P-->>T: Planned state, unknowns, replacement paths
  end
  T->>B: Unlock
  T-->>E: Diff and p.tfplan
```

---
<!-- talk -->
## Apply: execute the saved plan

```mermaid D07.6 Sequence of applying a saved plan
sequenceDiagram
  autonumber
  participant E as Engineer
  participant T as tofu core
  participant B as State backend
  participant P as Provider process
  participant A as Target API
  E->>T: tofu apply p.tfplan
  T->>B: Lock, check lineage and serial
  loop Graph walk
    T->>P: ApplyResourceChange(planned)
    P->>A: Create, update, or delete
    A-->>P: Result
    P-->>T: New state
    T->>T: Compare with the planned values
  end
  T->>B: Write state (serial N+1), unlock
  T-->>E: Summary and outputs
```

---
## Why a graph

- Every reference creates an edge: `subnet_id = net.id` means "network first".
- Nodes without a path between them run at the same time.
- Destroy walks the same edges in the opposite direction.
- The graph is directed and acyclic, so an order always exists.

---
## The graph of the lab topology

```mermaid D07.2 Dependency graph of a builder with a persistent cache
flowchart BT
  prov["provider libvirt"]
  pool["libvirt_pool.lab"] --> prov
  net["libvirt_network.lab"] --> prov
  base["libvirt_volume.base"] --> pool
  root["libvirt_volume.root"] --> base
  cache["libvirt_volume.sstate_cache"] --> pool
  seed["libvirt_volume.seed"] --> pool
  dom["libvirt_domain.builder"] --> root
  dom --> cache
  dom --> seed
  dom --> net
```

An arrow reads "depends on". `tofu graph` prints the same direction.

::: notes
Render the graph of any configuration with Graphviz:

```bash
tofu graph | dot -Tsvg > graph.svg
tofu graph -plan=p.tfplan | dot -Tsvg > apply-graph.svg
```

The configuration graph and the apply graph differ. The apply graph contains only planned actions, expanded instances, and separate nodes for the destroy half of each replacement.
:::

---
## Building the graph

1. Add a node for each resource, variable, local, output, module, and provider.
2. Expand `count` and `for_each` into instances.
3. Connect references and `depends_on`.
4. Add provider nodes: configure first, close last.
5. Reject cycles, then remove redundant edges (transitive reduction).

::: notes
`depends_on` is for dependencies that no expression shows, such as an access policy that must exist before a service starts. It has a cost: every value of the dependent object can become unknown during the plan, which makes the plan less precise. Prefer a real reference.
:::

---
## Walking the graph

```mermaid D07.3 Concurrent walk with parallelism 2
flowchart LR
  subgraph T1["step 1"]
    a1["pool"]
    a2["network"]
  end
  subgraph T2["step 2"]
    b1["base"]
    b2["cache"]
  end
  subgraph T3["step 3"]
    c1["root"]
    c2["seed"]
  end
  subgraph T4["step 4"]
    d1["builder"]
  end
  T1 --> T2 --> T3 --> T4
```

- `-parallelism=10` is the default. It limits concurrent operations.
- Raise it for slow, independent APIs. Lower it when the API throttles you.

::: notes
In Lab 07, six independent one-second operations take about 6 seconds with `-parallelism=1` and about 1 second with `-parallelism=6`. The gain stops at the width of the graph: a chain of ten dependent resources takes the same time at any setting.
:::

---
## Objects in memory during a change

```mermaid D07.4 One resource across configuration, plan, and state (object diagram)
classDiagram
  class builder["builder : ResourceConfig"] {
    address = "libvirt_domain.builder"
    for_each = [arm64, riscv64]
  }
  class arm64["arm64 : ResourceInstance"] {
    address = "libvirt_domain.builder[arm64]"
    schema_version = 0
  }
  class riscv64["riscv64 : ResourceInstance"] {
    address = "libvirt_domain.builder[riscv64]"
    schema_version = 0
  }
  class change1["change1 : PlannedChange"] {
    actions = ["update"]
    before.memory = 4096
    after.memory = 8192
  }
  class prod["prod : StateSnapshot"] {
    version = 4
    serial = 42
    lineage = "ff4a7ca7-..."
  }
  builder --> arm64 : expands to
  builder --> riscv64 : expands to
  change1 --> arm64 : targets
  prod o-- arm64
  prod o-- riscv64
```

---
<!-- talk -->
## Reading a plan

![I07 Annotated plan output](assets/i07-plan.svg)

::: notes
Read a plan in this order: the summary line, then every destroy and replacement, then the attribute that forces each replacement, then the updates. Creations are rarely the dangerous part.

A replacement is `-/+` (destroy first) or `+/-` (create first, with `create_before_destroy`). The text `# forces replacement` marks the attribute that caused it.
:::

---
## Options that bend the plan

| Option | Legitimate use | Risk |
|---|---|---|
| `-refresh=false` | Skip reads on a large, stable state | Plans against stale data |
| `-refresh-only` | Accept or inspect external changes | Accepts a mistake into state |
| `-replace=ADDR` | Rebuild a damaged object | Destroys dependent data |
| `-target=ADDR` | Recover from a broken apply | Hides missing dependencies |
| `-exclude=ADDR` | Continue while one API is down | Leaves partial configuration |

> **Pitfall.** Routine use of `-target`. If you need it every week, the state is too large or a dependency is missing.

---
## What happens when an apply fails

```mermaid D07.5 Partial failure and recovery
flowchart LR
  S["Apply runs"] --> F{"Operation fails?"}
  F -- no --> OK["Record new state"]
  F -- yes --> C{"Did the API create<br/>the object?"}
  C -- "yes, provider returned state" --> TA["Record it as tainted"]
  C -- "no" --> NO["Record nothing"]
  C -- "unknown, connection lost" --> OR["Possible orphan<br/>check the API by hand"]
  TA --> D["Skip dependents<br/>finish independent branches"]
  NO --> D
  OR --> D
  D --> W["Write state, exit 1"]
  W --> R["Next plan covers the remaining work"]
```

There is no rollback. OpenTofu records what happened, and the next plan continues from there.

---
<!-- talk -->
## Interrupting an apply

| Signal | Effect | Lab 07 result |
|---|---|---|
| First SIGINT | Stops starting work, waits, writes state | 3 finished resources and 1 tainted, all in state |
| Second SIGINT | Exits without waiting | Same risk as SIGKILL |
| SIGKILL | Immediate stop | 3 finished resources, **0 in state** |

State snapshots are persisted every 20 seconds at most. A killed process loses everything since the last one.

::: notes
This result surprises many engineers. The log says `Creation complete` three times, but the state file does not know the three objects. The next apply creates them again, and the first copies become orphans.

Consequences for automation:

- Give CI jobs a termination grace period longer than your slowest operation.
- Never cancel a running apply job to free a runner.
- After a killed apply, compare the log with the state before you run again.
:::

---
## Inside a plan file

A `.tfplan` file is a ZIP archive that contains:

- the configuration snapshot, including modules
- the prior state and the refreshed state
- the planned changes, with variable values
- the dependency lock file

It is tied to one state lineage and serial. After any other apply, OpenTofu refuses it: `Saved plan is stale`.

> A plan file contains secrets in plaintext unless you encrypt it (Module 16).

---
## Lab 07: cycles, speed, and interruption

1. Validate the starting configuration and draw the cycle that it reports.
2. Break the cycle by moving shared values into `locals`.
3. Compare the apply time at parallelism 1 and 6.
4. Interrupt one apply with SIGINT and another with SIGKILL. Compare the log with `tofu state list` each time.

```hcl include=labs/lab-07/start/main.tofu block='resource "terraform_data" "network"'
```

Verify: `labs/lab-07/verify.sh`

::: notes
### Review questions

1. Two resources have no reference between them, but the second fails if the first is missing. Which options do you have, and what does each one cost?
2. Why does a replacement with `create_before_destroy` need two graph nodes?
3. The pipeline was killed after 15 seconds. What do you check before the next apply?

### References

- [Resource graph](https://opentofu.org/docs/internals/graph/)
- [TF_STATE_PERSIST_INTERVAL](https://opentofu.org/docs/cli/config/environment-variables/)
:::
