---
id: "22"
title: "Scaling and orchestration"
goal: "Keep plans fast and teams independent."
part: 5
day: 5
duration: {lecture: 30, lab: 0}
---
## What makes a plan slow

- Each managed resource costs at least one API read.
- `-parallelism` helps until the API throttles you. After that, it makes things worse.
- A few slow data sources can dominate everything else.
- Large states take longer to download, decrypt, and write.

Measure with traces before you split anything.

---
## Where to cut

Good boundaries follow **ownership**, **rate of change**, **blast radius**, and **lifetime**.

```mermaid D22.1 Stack dependency graph
flowchart LR
  B["bootstrap<br/>state backend, OpenBao<br/>yearly"] --> N["network<br/>monthly"]
  N --> S["shared services<br/>registry, forge<br/>monthly"]
  N --> C["build farm<br/>weekly"]
  S --> C
  C --> H["HIL reservations<br/>hourly"]
```

Fast-changing stacks depend on slow ones, never the other way round.

---
## Environments

```mermaid D22.2 Multi-environment deployment layout
flowchart TB
  M["Versioned modules in the OCI registry"]
  subgraph DEV["Development account"]
    D1["network"] --> D2["build farm"]
  end
  subgraph STG["Staging account"]
    S1["network"] --> S2["build farm"]
  end
  subgraph PRD["Production account"]
    P1["network"] --> P2["build farm"]
  end
  M -- "2.2.0-rc1" --> DEV
  M -- "2.1.0" --> STG
  M -- "2.0.3" --> PRD
```

Promote a **module version**, not a branch. One thin root module per environment pins the version and sets the inputs.

---
## Repository layout

| | Monorepo | One repository per stack |
|---|---|---|
| Change across stacks | One pull request | Several, in order |
| Access control | Path rules | Native |
| CI | Must detect affected stacks | Simple |
| Shared modules | Relative paths | Published versions |

To find affected stacks, list the changed files, map them to stacks, then add every stack that uses a changed local module.

---
## Orchestrating dependent stacks

```mermaid D22.3 Orchestrator selection
flowchart LR
  A{"More than about<br/>10 stacks?"} -- no --> P["Plain CI<br/>one job per stack"]
  A -- yes --> B{"Main problem?"}
  B -- "repeated backend and<br/>input code" --> T["Terragrunt"]
  B -- "order and approval<br/>across teams" --> H["Dedicated platform"]
  B -- "both, and no third party" --> S["Self-hosted platform<br/>or Terragrunt in CI"]
```

::: notes
Early evaluation (1.8) and `for_each` on providers (1.9) removed several reasons for a wrapper: a backend key can now contain a variable. Check whether plain OpenTofu solves your problem before you add a layer.
:::

---
## The platform model

- **Paved road**: tested modules with safe defaults. Leaving it is allowed, and visible.
- **Self-service**: a small input file in a pull request creates a complete environment.
- **Quotas**: in the module, in policy, and in the target account
- **Cost estimate** in the pull request, as a review signal and not as a gate

> **Pitfall.** Splitting too finely. Twenty stacks with hidden ordering are harder to operate than one state that takes three minutes to plan.

::: notes
### Review questions

1. A stack takes 12 minutes to plan. Which three measurements do you make first?
2. Two stacks need values from each other. What does that tell you about the boundary?
3. How do you roll back a module version in production?
:::
