---
id: "17"
title: "Secrets, ephemeral values, and OpenBao"
goal: "Keep secrets out of state, plans, and logs."
part: 4
day: 4
duration: {lecture: 30, lab: 40}
---
## Where secrets leak

```mermaid D17.2 Secret propagation (data flow)
flowchart LR
  S["Secret"] --> ENV["Environment<br/>TF_VAR_*"]
  S --> VAR["*.tfvars in Git"]
  ENV --> T["tofu process"]
  VAR --> T
  T --> ST[("State")]
  T --> PL["Plan file, plan JSON"]
  T --> LOG["TF_LOG, CI log"]
  T --> CI["cloud-init user data"]
  ENV --> PR["Every provider process"]
  CI --> VM["Metadata service,<br/>disk of the VM"]
  ST --> BK["Backups, old versions"]
```

---
<!-- talk -->
## Masking is not removal

| | On screen | In plan file | In state |
|---|---|---|---|
| Plain variable | Visible | Yes | Yes |
| `sensitive = true` | Masked | **Yes** | **Yes** |
| `ephemeral = true` | Masked or absent | No | No |
| Write-only argument | Absent | No | No |

---
<!-- talk -->
## Ephemeral resource plus write-only argument

```hcl include=labs/lab-17/solution/main.tofu block='ephemeral "random_password" "db"'
```

```hcl include=labs/lab-17/solution/main.tofu block='resource "vault_kv_secret_v2" "db"'
```

OpenTofu generates the password, sends it to OpenBao, and forgets it.

::: notes
OpenTofu cannot compare a value that it does not store, so it cannot see that a write-only argument changed. The `_wo_version` argument is the trigger: raise it to send a new value. Until then, the password in OpenBao stays the same, even though the ephemeral resource generates a different one on every run.
:::

---
## Life of an ephemeral resource

```mermaid D17.1 Open, renew, close
sequenceDiagram
  autonumber
  participant T as tofu core
  participant P as Provider
  participant B as OpenBao
  participant D as Database provider
  T->>P: OpenEphemeralResource
  P->>B: Request dynamic credentials
  B-->>P: User, password, lease 15 min
  P-->>T: Values, renew before 10 min
  T->>D: Configure with the credentials
  loop Until dependents finish
    T->>P: RenewEphemeralResource
    P->>B: Renew lease
  end
  T->>P: CloseEphemeralResource
  P->>B: Revoke lease
```

It opens once in the plan and again in the apply. Both phases need access to the source.

---
## Choose a mechanism

```mermaid D17.3 Mechanism selection
flowchart LR
  A{"Can workload identity<br/>replace the secret?"} -- yes --> O["OIDC federation<br/>no secret at all"]
  A -- no --> B{"Does OpenTofu need<br/>to see the value?"}
  B -- no --> R["Pass a path or name<br/>the workload reads OpenBao"]
  B -- yes --> C{"Write-only or<br/>ephemeral support?"}
  C -- yes --> E["Ephemeral value"]
  C -- no --> S["sensitive value<br/>+ encrypted state<br/>+ rotation"]
```

The best secret is the one that OpenTofu never handles.

---
## Dynamic credentials

- OpenBao creates a database user or cloud key **on request**, with a lease.
- A leaked credential expires within minutes.
- The audit log links each credential to one pipeline run.

Static keys in CI variables have none of these properties. Replace them first.

---
## OIDC federation

1. The CI platform signs a token: repository, branch, environment, job.
2. OpenBao or the cloud checks the signature and the claims.
3. It returns a credential that lives for minutes.

Bind the role to **exact** claims. `repo:acme/*` lets any repository in the organization take your production role.

---
## SOPS and encrypted files

- SOPS encrypts the values in a YAML or JSON file and keeps the keys readable, so Git diffs still work.
- It fits small teams, bootstrap secrets, and offline sites.
- A decrypted value read through a normal data source lands in the state. Use an ephemeral source.

> **Pitfall.** Write-only arguments need provider support. Check the schema first: `tofu providers schema -json | jq '.. | select(.write_only? == true)'`

---
## Lab 17: prove the absence

1. Store a password through a `sensitive` variable. Find it in the state and in the plan JSON.
2. Switch to an ephemeral password and a write-only argument.
3. Search the state, the plan file, and the plan JSON again.
4. Rotate by raising the version.

Verify: `labs/lab-17/verify.sh`

::: notes
A search for a secret can fail for a bad reason. JSON encodes `<`, `>`, and `&` as escape sequences, so `grep` misses a password that contains them. The labs generate letters and digits only. In real scans, decode first and compare values.

### Review questions

1. Why does the ephemeral password change on each run while the stored one does not?
2. cloud-init receives a database password. Who can read it on the VM?
3. A `sensitive` output feeds another stack through `terraform_remote_state`. What does that stack's team gain access to?

### References

- [Ephemerality](https://opentofu.org/docs/language/ephemerality/)
- [Write-only attributes](https://opentofu.org/docs/language/ephemerality/write-only-attributes/)
:::
