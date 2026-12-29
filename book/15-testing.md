---
id: "15"
title: "Testing strategy and tofu test"
goal: "Place each check at the cheapest level that catches the defect."
part: 4
day: 4
duration: {lecture: 40, lab: 55}
---
<!-- talk -->
## The IaC test pyramid

![I15 Test levels with typical run time and cost](assets/i15-pyramid.svg)

---
## Match the defect to the level

```mermaid D15.2 Which level catches which defect
flowchart LR
  D["Defect"] --> A{"Visible in<br/>source code?"}
  A -- yes --> L["fmt, validate, lint,<br/>source policy"]
  A -- no --> B{"Visible in<br/>a plan?"}
  B -- yes --> P["Plan test with mocks,<br/>plan policy"]
  B -- no --> C{"One module<br/>enough?"}
  C -- yes --> I["Apply test on<br/>real objects"]
  C -- no --> E["End-to-end test in a<br/>short-lived environment"]
```

---
## A contract test

```hcl include=modules/kvm-node/tests/inputs.tftest.hcl block='run "defaults"'
```

- `run` executes a real `plan` or `apply` of the module.
- `assert` compares planned or actual values.
- Files end in `.tftest.hcl` or `.tofutest.hcl`, next to the module or in `tests/`.

---
## Test that bad input fails

```hcl include=modules/kvm-node/tests/inputs.tftest.hcl block='run "rejects_small_memory"'
```

`expect_failures` turns the failure into a pass. If the validation disappears, the test fails.

::: notes
Lab 15 proves this with a mutation: it changes `>= 512` to `>= 1` and expects the suite to fail. Try such mutations on your own tests. A test that never fails when you break the code protects nothing.
:::

---
## What a test run does

```mermaid D15.1 Sequence of tofu test
sequenceDiagram
  autonumber
  participant C as tofu test
  participant M as Module under test
  participant P as Provider or mock
  C->>C: Load the test files
  loop Each run block, in order
    C->>M: Merge variables, plan
    M->>P: PlanResourceChange
    P-->>M: Planned values
    opt command = apply
      M->>P: ApplyResourceChange
      P-->>M: Real or generated values
    end
    C->>C: Evaluate asserts and expect_failures
  end
  C->>P: Destroy in reverse order
  C-->>C: Report, exit 1 if a run failed
```

`command = apply` is the **default**. State it explicitly when you use a real provider.

---
## Mocks and overrides

- `mock_provider "libvirt" {}`: no process, no API, generated values for computed attributes
- `override_resource`, `override_data`, `override_module`: fix one value
- Overrides can target one instance:

```hcl include=labs/lab-15/solution/per-instance.tftest.hcl
```

> **Pitfall.** Mocks validate your logic. They say nothing about the API. All five `kvm-node` tests passed with a boot disk layout that no VM could start.

::: notes
That is a true story from the preparation of this course. The first version of the module attached disks by pool and volume name. The plan was valid and the mocks were happy, but on hosts with AppArmor, libvirt could not open the backing file. A second version attached the cloud-init seed as a SATA CD-ROM, and the Debian cloud kernel has no driver for it. Only a real boot found both problems.
:::

---
## Ephemeral environments

- Give every run a unique prefix, so parallel runs never collide.
- Label objects with the run ID and an expiry time.
- Destroy in a step that always runs, even after a failure.
- Add a scheduled cleanup job for what that step misses.
- Set a quota on the test account. It bounds the cost of a bug.

---
## When to use Go or Python instead

Use `tofu test` for one module. Use Terratest, or `pytest` with `testinfra`, when the test must:

- log in to a machine and inspect it
- retry until a distributed system converges
- drive several stacks in order

The labs use plain Bash `verify.sh` scripts for this, because they need nothing else on the workstation.

---
## Lab 15: test the kvm-node module

1. Run the contract tests with the mocked provider.
2. Weaken a validation and confirm that a test fails.
3. Override one instance of a `for_each` resource.
4. Run Lab 24, the real end-to-end test, and compare the run times.

Verify: `labs/lab-15/verify.sh`

::: notes
### Review questions

1. Which level catches a wrong CIDR in a variable default? A missing IAM permission?
2. Why can a mocked test pass while the plan fails in production?
3. A test run was killed. Where are its objects, and how do you find them?

### References

- [Testing command](https://opentofu.org/docs/cli/commands/test/)
:::
