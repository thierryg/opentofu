---
id: "20"
title: "CI/CD pipelines"
goal: "Build a pipeline in which the reviewed plan is the applied plan."
part: 5
day: 5
duration: {lecture: 35, lab: 55}
---
<!-- talk -->
## Trust boundaries in delivery

```mermaid D20.1 From pull request to apply
sequenceDiagram
  autonumber
  participant D as Developer
  participant G as Git forge
  participant P as Plan job, read role
  participant O as Policy gate
  participant A as Apply job, write role
  participant K as OpenBao
  participant R as Reviewer
  D->>G: Open pull request
  G->>P: Start on isolated runner
  P->>K: Exchange OIDC token
  K-->>P: Short-lived read credentials
  P->>P: init -lockfile=readonly, plan -out
  P->>O: Plan JSON
  O-->>G: Pass or fail
  P->>G: Encrypted plan and its digest
  R->>G: Approve this commit and digest
  G->>A: Start in protected environment
  A->>K: Exchange OIDC token
  K-->>A: Short-lived write credentials
  A->>A: Verify digest, apply saved plan
```

---
## Stages

```mermaid D20.2 Pipeline stages and identities
flowchart LR
  subgraph N["No credentials"]
    F["fmt, validate"] --> S["Source policy"]
  end
  subgraph RO["Read role"]
    P["plan -out"] --> G["Plan policy"]
  end
  subgraph RW["Write role"]
    A["apply saved plan"] --> V["Second plan<br/>must be empty"]
  end
  S --> P
  G --> H{"Approval"}
  H --> A
```

---
## The apply script

```bash include=labs/lab-20/solution/ci/apply.sh
```

---
## What each check stops

| Check | Attack or mistake |
|---|---|
| Digest equals the approved one | Artifact swapped after approval |
| Commit equals the approved one | Plan from another branch |
| Age limit | Approval from last week |
| Stale plan, checked by `tofu` | State changed since the plan |
| Read-only lock file | Different provider in apply |

> **Pitfall.** Planning again in the apply job. It is convenient, and it invalidates the review.

---
## The plan is a sensitive artifact

- Encrypt it. `ci/plan.sh` refuses to run without `TF_ENCRYPTION`.
- `plan.json` is always plaintext. Evaluate it inside the job, then delete it.
- Set a short retention and limit who can download artifacts.
- Do not paste a full plan into a public pull request comment.

---
## Apply before or after merge

| | Before merge | After merge |
|---|---|---|
| Main branch reflects reality | Only if apply succeeds | Until apply fails |
| Failed apply | Fix in the same pull request | Needs a new pull request |
| Concurrent pull requests | Need a lock per stack | Serialized by merges |
| Fits | Atlantis-style tools | Most CI systems |

Pick one and write it down. Mixing both leaves nobody sure what main means.

---
## Life of a change request

```mermaid D20.3 Change request states
stateDiagram-v2
  direction LR
  [*] --> Open
  Open --> Checked: source gates pass
  Checked --> Planned: plan saved
  Planned --> Blocked: policy denies
  Blocked --> Open: new commit or waiver
  Planned --> Approved: review of digest
  Approved --> Open: new commit
  Approved --> Expired: older than 1 hour
  Expired --> Checked: plan again
  Approved --> Applied: apply succeeds
  Approved --> Partial: apply fails
  Partial --> Checked: fix and plan again
  Applied --> [*]
```

---
## Concurrency

- One run per **state**, not per repository.
- Queue applies. Never cancel a running one (Module 07 shows why).
- Set the termination grace period above your slowest operation.

```yaml
concurrency:
  group: tofu-production
  cancel-in-progress: false
```

---
## Three forges, one design

| | Forgejo Actions | GitLab CI | GitHub Actions |
|---|---|---|---|
| Serialize | `concurrency` | `resource_group` | `concurrency` |
| Approval | Protected branch | Protected environment | Environment reviewers |
| Pass the digest | Job output | dotenv report | Job output |
| Workload identity | Check your version | `id_tokens` | `id-token: write` |

The scripts in `ci/` do the work. The workflow files only connect them, so you can move between forges and test the logic on a laptop.

::: notes
The lab contains `.forgejo/workflows/tofu.yaml` and `.gitlab-ci.yml`. Pin actions and images by digest before you use them. A tag such as `@v4` can move, which is exactly the attack that Module 18 describes.
:::

---
## Dedicated platforms

- **Atlantis**: self-hosted, driven by pull request comments. It holds the credentials of every stack, so isolate it.
- **Hosted platforms** (Spacelift, Scalr, env0): policies, drift, and approvals included. A third party holds your credentials or can request them.
- **Plain CI**: more scripts, fewer trusted parties.

Compare them by **who can run code with which credentials**, then by features.

---
## Lab 20: attack your own pipeline

1. Run plan, gate, and apply as three separate steps.
2. Modify the plan file after approval.
3. Present the plan with another commit, then after its expiry.
4. Push a change that destroys a protected object.

Verify: `labs/lab-20/verify.sh`

::: notes
The script tests the pipeline logic without a forge. To see it in Forgejo, start `make lab-up`, create a repository from `labs/lab-20/solution/`, and register a runner with the labels `tofu-isolated` and `tofu-production`. The runner is not part of the compose file, because it needs access to a container engine and deserves a separate machine.

### Review questions

1. Where must the approved digest come from, and why not from the artifact store?
2. Your apply job failed halfway. What does the next plan show?
3. Who can edit the workflow file, and does that person need approval?

### References

- [Running OpenTofu in automation](https://opentofu.org/docs/intro/core-workflow/)
:::
