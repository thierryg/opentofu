---
id: "10"
title: "Backends, locking, and isolation"
goal: "Choose a backend and limit the blast radius."
part: 2
day: 2
duration: {lecture: 45, lab: 55}
---
## What a backend provides

1. **Storage** for state snapshots
2. **Locking**, so two writers never overlap
3. **Workspaces**, several states under one configuration

Not every backend provides all three, and none of them encrypts state on the client. That is a separate layer (Module 16).

---
<!-- talk -->
## Common backends

| Backend | Locking | History | Good for |
|---|---|---|---|
| `local` | File lock on one machine | One backup file | Learning, bootstrap |
| `s3` | Lock object or DynamoDB | Bucket versioning | AWS and compatible stores |
| `gcs`, `azurerm` | Native | Object versioning | Their own clouds |
| `pg` | Advisory lock | Your database backups | On-premises, this course |
| `http` | If the server implements it | Server dependent | GitLab managed state |
| `kubernetes` | Lease object | None | Small states near a cluster |

::: notes
Other backends in 1.13 include `consul`, `cos`, `oss`, and `remote`. The `kubernetes` backend stores state in a Secret, which limits its size to about 1 MiB.
:::

---
## Two applies at once

```mermaid D10.1 Locking serializes writers
sequenceDiagram
  autonumber
  participant A as Pipeline A
  participant B as Backend
  participant C as Pipeline B
  A->>B: Lock state
  B-->>A: Lock ID 1
  C->>B: Lock state
  B-->>C: Refused, held by A since 10:02
  C->>C: Retry until -lock-timeout
  A->>B: Write serial 43
  A->>B: Unlock
  C->>B: Lock state
  B-->>C: Lock ID 2
  C->>B: Read serial 43
```

`-lock-timeout=60s` turns a collision into a short wait. `-lock=false` turns it into a corrupted state.

---
## S3 without DynamoDB

```hcl
terraform {
  backend "s3" {
    bucket       = "acme-tofu-state"
    key          = "network/${var.environment}.tfstate"
    region       = "eu-west-3"
    use_lockfile = true
  }
}
```

- `use_lockfile` (1.10) creates a lock object with a **conditional write**: `If-None-Match: *`.
- Turn on bucket versioning. It is your state backup.
- To migrate, enable both locks for a transition period, then remove `dynamodb_table`.

::: notes
S3 Object Lock is unrelated. It is a retention feature that prevents deletion. State locking uses conditional writes.

> **Pitfall.** S3-compatible servers differ in their support for conditional writes. A server that ignores the header accepts both writers. Prove it before you trust it: run two concurrent applies and confirm that one is refused.
:::

---
## Test S3 behavior honestly

- Native locking needs **conditional writes** (`If-None-Match`). "S3 compatible" does not guarantee them.
- Test your storage before you trust it: write the same key twice with `If-None-Match: *`. The second write must return `412`.
- An emulator proves that your configuration parses. It does not prove how AWS behaves.

::: notes
Older courses use MinIO or LocalStack. The MinIO repository is no longer maintained, and LocalStack images now need an account token. This course uses the PostgreSQL backend for its labs, because its locks are real and it needs no emulation.
:::

---
## PostgreSQL

- One schema per project, one row per workspace
- Locking uses session-level **advisory locks**
- A lock disappears when its connection closes, so a dead client cannot leave a stale lock

```hcl include=labs/lab-10/solution/backend.tofu.example
```

Put the connection string in `PG_CONN_STR`. A password in the backend block ends up in `.terraform/`.

---
## Stale locks

| Backend | After the client dies |
|---|---|
| `pg` | Released with the connection |
| `s3`, `gcs`, `azurerm` | Can stay until someone removes it |
| `local` | Released by the kernel |

Before `tofu force-unlock ID`:

1. Read the lock details: who, when, which operation.
2. Prove that the process is dead, not slow.
3. Unlock, then plan. Compare the plan with the log of the dead run.

---
## Topology

```mermaid D10.2 Backend deployment with separate states and identities
flowchart LR
  subgraph R1["Runner, read role"]
    PL["plan jobs"]
  end
  subgraph R2["Runner, write role"]
    AP["apply jobs"]
  end
  subgraph DB["State service, private network"]
    N[("network state")]
    C[("compute state")]
    H[("hil state")]
  end
  BK["Encrypted backups<br/>another site"]
  PL -- "read" --> N
  PL -- "read" --> C
  AP -- "read, write" --> N
  AP -- "read, write" --> C
  AP -- "read, write" --> H
  DB --> BK
```

::: notes
A plan needs to read state, and by default also to lock it, which is a write. Two options exist for a strictly read-only plan role: plan with `-lock=false` and accept that a concurrent apply makes the plan stale, or give the role permission on the lock object only.
:::

---
## How to split state

```mermaid D10.3 State split criteria
flowchart LR
  Q1{"Different owner<br/>or approver?"} -- yes --> S["Split"]
  Q1 -- no --> Q2{"Different rate<br/>of change?"}
  Q2 -- yes --> S
  Q2 -- no --> Q3{"Would a mistake here<br/>destroy the other part?"}
  Q3 -- yes --> S
  Q3 -- no --> Q4{"Plan slower than<br/>a few minutes?"}
  Q4 -- yes --> S
  Q4 -- no --> K["Keep together"]
```

---
## Isolation by directory, workspace, or account

| | Separate directory | Workspace | Separate account |
|---|---|---|---|
| Different backend credentials | Yes | **No** | Yes |
| Risk of applying to the wrong one | Low | High | Lowest |
| Code duplication | A thin root module | None | A thin root module |

Workspaces suit short-lived copies of one stack, such as a test per branch. They are not a security boundary between development and production.

---
## Sharing data between states

- `terraform_remote_state` reads **every** output, and needs access to the **whole** state.
- A published contract exposes only what you choose: a small JSON document, a DNS record, a secret path.

The labs use a contract: the network stack exports one `contract` output, and the compute stack receives it as a typed variable.

::: notes
### The bootstrap problem

Who creates the bucket or database that stores the state? Keep the bootstrap stack small. Create it with local state, migrate that state into the new backend, and document how to rebuild it by hand. Do not let the state service depend on anything that its own state describes.
:::

---
## Lab 10: migrate, race, recover

1. Migrate a local state to PostgreSQL with `tofu init -migrate-state`.
2. Hold the lock with a slow apply and start a second plan.
3. Kill the holder and watch `pg_locks`.

```sql
select pid, granted from pg_locks where locktype = 'advisory';
```

Verify: `labs/lab-10/verify.sh`

::: notes
### Review questions

1. Your plan job has no write access to the bucket. What happens with `use_lockfile`?
2. Why is a workspace a weak boundary for production?
3. Which failure does `-lock-timeout` handle, and which one does it hide?

### References

- [S3 backend](https://opentofu.org/docs/language/settings/backends/s3/)
- [PostgreSQL backend](https://opentofu.org/docs/language/settings/backends/pg/)
- [State locking](https://opentofu.org/docs/language/state/locking/)
:::
