---
id: "26"
title: "Capstone"
goal: "Combine the course in one reviewed delivery."
part: 5
day: 5
duration: {lecture: 10, lab: 70}
---
## Scenario

Deliver a secured embedded Linux build platform from an empty repository.

```mermaid D26.1 Capstone target
flowchart LR
  subgraph NET["Network stack, own state"]
    N["Isolated network"]
    P["Storage pool, base image"]
  end
  subgraph CMP["Compute stack, encrypted state"]
    B["Builder VM"]
    H["HIL controller VM"]
    C[("Build cache")]
    R["Board reservation"]
  end
  NET -- "contract" --> CMP
  B --- C
  R --> API["HIL API"]
  K["OpenBao Transit"] --- CMP
  G["Plan policy"] --> CMP
```

---
## Required result

- One network state and one compute state, with a documented contract
- A builder and a controller VM from the tested module
- A board reservation through the custom provider
- Encrypted state and plan, with enforcement
- Only an approved, saved plan is applied
- A policy blocks the destruction of the build cache
- Recovery from a fault that the instructor injects

---
## Scoring

| Criterion | Weight |
|---|---|
| Correctness and an empty second plan | 25% |
| Security controls, no secret in state | 25% |
| Module interface and tests | 20% |
| Pipeline integrity | 15% |
| Fault recovery and explanation | 15% |

---
## Path through the assessment

```mermaid D26.2 Assessment path
flowchart LR
  A["Scaffold<br/>10 min"] --> B["Compute stack<br/>25 min"]
  B --> C["Encryption<br/>and policy<br/>15 min"]
  C --> D["Fault injected<br/>10 min"]
  D --> E["Explain<br/>10 min"]
  E --> F{"Second plan<br/>empty?"}
  F -- yes --> G["Pass"]
  F -- no --> D
```

::: notes
The scaffold in `labs/capstone/scaffold/` lists what you may reuse. The reference solution and its test are in `labs/capstone/solution/` and `labs/capstone/verify.sh`. The test:

1. plans, checks the policy, and applies the saved plan
2. logs in to both VMs and checks the board owner
3. confirms that state and plan are encrypted
4. confirms that the policy refuses a destroy plan
5. deletes a VM and the reservation behind OpenTofu's back, then repairs both with one apply

### For the instructor

Choose one fault that the participant has not seen: a deleted VM, a released reservation, a rotated Transit key, a modified plan file, or an old copy of the state. Score the explanation as much as the repair.

### Where to go next

Build the scaffold from nothing, put Lab 20's pipeline in front of it, and replace the mock controller with your own hardware.
:::
