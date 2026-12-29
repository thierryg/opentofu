---
id: "19"
title: "Static analysis and policy as code"
goal: "Turn requirements into automated gates that explain themselves."
part: 4
day: 4
duration: {lecture: 30, lab: 40}
---
## Layered gates

```mermaid D19.1 What each gate sees
flowchart LR
  A["fmt, validate"] --> B["Lint<br/>TFLint, -lint"]
  B --> C["Source policy<br/>Conftest on HCL"]
  C --> D["Security scan<br/>Trivy, Checkov"]
  D --> P["tofu plan"]
  P --> E["Plan policy<br/>Conftest on JSON"]
  E --> R["Human review"]
  R --> X["apply"]
```

Everything left of `tofu plan` must assume that the code is hostile.

---
## Stop mistakes before the push

```yaml
# .pre-commit-config.yaml
repos:
  - repo: local
    hooks:
      - id: tofu-fmt
        name: tofu fmt
        entry: tofu fmt -check -diff
        language: system
        files: \.(tofu|tf|tfvars)$
      - id: source-policy
        name: source policy
        entry: conftest test --parser hcl2 --policy policies --namespace source
        language: system
        files: \.(tofu|tf)$
```

- Hooks give fast feedback. They are not a control, because anybody can skip them. CI runs the same checks.
- `.gitignore`: `.terraform/`, `*.tfstate*`, `*.tfplan`, `crash.log`, secret `*.tfvars`
- Do **not** ignore `.terraform.lock.hcl`.

---
## Source or plan?

| | Source scan | Plan scan |
|---|---|---|
| Runs before any provider code | **Yes** | No |
| Sees resolved variables and modules | Partly | **Yes** |
| Sees what will be destroyed | No | **Yes** |
| Sees unmanaged objects | No | No |
| Needs credentials | No | For the plan |

You need both. Neither one sees what someone changes in the console.

---
## Scanners

- **TFLint**: provider-aware lint rules, unused declarations, invalid values
- **Trivy**: misconfiguration scanning. It replaces tfsec, whose rules moved to Trivy.
- **Checkov**: large rule set mapped to compliance frameworks
- **`tofu validate -lint=all`**: EXPERIMENTAL built-in rules (1.13)

> **Pitfall.** A scanner can skip `.tofu` files or 1.12 syntax **without an error**. Add a canary file that must fail in every run.

```hcl include=labs/lab-19/solution/canary.tofu.txt block='data "external" "canary"'
```

---
## Policy with OPA and Conftest

```rego
deny contains msg if {
	some rc in input.resource_changes
	rc.type in {"libvirt_volume", "libvirt_pool"}
	"delete" in rc.change.actions
	msg := sprintf("%s would be destroyed", [rc.address])
}
```

- Open Policy Agent (OPA) evaluates rules written in Rego over any JSON.
- Conftest wraps it for files and CI: rules named `deny` fail the job, and rules named `warn` do not.

---
## Evaluate a plan

```mermaid D19.2 Plan evaluation
sequenceDiagram
  autonumber
  participant P as Plan job
  participant T as tofu
  participant C as Conftest
  participant B as Policy bundle
  participant R as Reviewer
  P->>T: plan -out=p.tfplan
  P->>T: show -json p.tfplan
  T-->>P: plan.json, contains secrets
  P->>C: test plan.json
  C->>B: Load policies and waivers
  C-->>P: deny and warn messages
  P->>P: Delete plan.json
  P-->>R: Messages next to the diff
```

---
## Rules, findings, waivers

```mermaid D19.3 Policy model used in the labs
classDiagram
  direction LR
  class Rule {
    +id
    +severity
  }
  class Finding {
    +rule
    +address
    +text
  }
  class Waiver {
    +rule
    +address
    +owner
    +expires
  }
  class Result {
    +deny
    +warn
  }
  Rule "1" --> "*" Finding : produces
  Waiver "0..1" --> "1" Finding : covers
  Finding --> Result : deny, or warn if waived
```

A waiver names **one rule and one address**, has an owner, and expires. A comment such as `#ignore` has none of these.

---
<!-- talk -->
## Destroying a protected object

```text
FAIL - plan.json - plan - [protected-destroy] terraform_data.cache
       would destroy a protected object
```

Lab 19 blocks this plan, then accepts it with a waiver that is valid for one day.

A good message says **what**, **where**, and **which rule**, so the author can fix it without asking you.

---
## Unknown is not a pass

```rego
warn contains msg if {
	some rc in changes
	rc.type == "aws_ebs_volume"
	rc.change.after_unknown.encrypted
	msg := sprintf("%s: encryption is unknown until apply", [rc.address])
}
```

A rule that reads only `change.after` finds no value, matches nothing, and stays silent. Always decide what `after_unknown` means for each rule.

---
## Policies are software

- Unit tests for each rule, in both directions
- A version for each bundle, distributed through your OCI registry
- Start new rules as `warn`, measure, then switch to `deny`
- Policies live in **another repository** than the code they check. Otherwise, one pull request can change both.

```bash
opa check --strict policies && opa test policies
```

---
## Lab 19: gates that explain themselves

1. Run the policy unit tests.
2. Prove that the source policy rejects the canary.
3. Plan the replacement of a protected cache. Read the denial.
4. Write a one-day waiver and run the gate again.

Verify: `labs/lab-19/verify.sh`

::: notes
Two traps found while writing these policies:

- Conftest treats rules whose name starts with `violation` as reserved and expects a different result shape. The lab uses `finding`.
- OPA stores time as 64-bit nanoseconds. A waiver date in the year 2999 overflows, and the rule fails without a message.

### Review questions

1. Why does the policy also check the `forget` action?
2. A team asks for a permanent waiver. What do you offer instead?
3. How do you know that your scanner still reads your files after an upgrade?

### References

- [JSON output format](https://opentofu.org/docs/internals/json-format/)
- [Linting](https://opentofu.org/docs/language/linting/)
- [Conftest](https://www.conftest.dev/)
:::
