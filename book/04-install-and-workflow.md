---
id: "04"
title: "Verified installation and CLI workflow"
goal: "Install a verified binary and master the core commands."
part: 1
day: 1
duration: {lecture: 30, lab: 45}
---
## Installation methods

| Method | Good for | Watch out for |
|---|---|---|
| Distribution package (deb, rpm, apk) | Workstations | Repository key management |
| Standalone archive | CI images, air-gapped hosts | You verify the signature |
| Container image, `-minimal` tag | Copying the binary into your own image | Not meant to run directly |
| Version manager (tenv, asdf) | Several projects, several versions | It downloads executables too |

> Avoid `curl ... | sudo bash`. It runs unreviewed code as root and skips your verification.

---
## Verify before you execute

```bash
V=1.13.14
BASE=https://github.com/opentofu/opentofu/releases/download/v$V
curl -fsSLO $BASE/tofu_${V}_linux_amd64.tar.gz
curl -fsSLO $BASE/tofu_${V}_SHA256SUMS
curl -fsSLO $BASE/tofu_${V}_SHA256SUMS.gpgsig
gpg --import opentofu.asc     # from https://get.opentofu.org/opentofu.asc
gpg --verify tofu_${V}_SHA256SUMS.gpgsig tofu_${V}_SHA256SUMS
sha256sum --ignore-missing -c tofu_${V}_SHA256SUMS
```

Key fingerprint: `E3E6 E43D 84CB 852E ADB0  051D 0C0A F313 E5FD 9F80`

::: notes
A checksum alone proves only that the download matches the file next to it. The signature on the checksum file links it to the project. Compare the fingerprint with a second source the first time, then store the key in your configuration repository.

The project also publishes a Sigstore signature and certificate (`.sig` and `.pem`), which `cosign verify-blob` checks against the identity of the release workflow.
:::

---
## The working directory

```mermaid D04.1 Working directory lifecycle
stateDiagram-v2
  direction LR
  [*] --> Bare: git clone
  Bare --> Initialized: init
  Initialized --> Validated: validate
  Validated --> Planned: plan -out
  Planned --> Applied: apply p.tfplan
  Applied --> Validated: edit
  Planned --> Validated: edit, plan is stale
  Applied --> Empty: destroy
  Initialized --> Bare: remove .terraform
```

`init` creates `.terraform/` (providers, modules, backend settings) and `.terraform.lock.hcl`. Commit the lock file. Never commit `.terraform/`.

---
## What `init` does

```mermaid D04.2 Sequence of tofu init
sequenceDiagram
  autonumber
  participant U as Engineer
  participant T as tofu
  participant M as Module source
  participant B as Backend
  participant R as Registry or mirror
  U->>T: tofu init
  T->>T: Early evaluation of module and backend arguments
  T->>M: Fetch modules
  M-->>T: Source code
  T->>B: Configure, offer migration if it changed
  B-->>T: State, if any
  T->>R: List versions, download packages
  R-->>T: ZIP, checksums, signature
  T->>T: Verify signature and lock file hashes
  T-->>U: .terraform/ and .terraform.lock.hcl
```

---
## Core commands

| Command | Reads the API | Changes the API |
|---|---|---|
| `fmt`, `validate`, `console` | No | No |
| `plan` | Yes | No, but it runs provider code |
| `apply` | Yes | Yes |
| `show`, `output`, `state list` | No, state only | No |
| `destroy` | Yes | Yes |

::: notes
`validate` checks syntax, types, and references. It needs provider schemas, so it needs `init` first. It does not need credentials, which makes it a good first CI step with `init -backend=false`.

`console` evaluates expressions against the current state. It is the fastest way to test a `for` expression or a `cidrsubnet` call.
:::

---
<!-- talk -->
## Why the saved plan matters

- `tofu apply` without a file plans again, then asks for approval.
- In automation, `-auto-approve` approves a plan that **nobody has read**.
- `tofu apply p.tfplan` executes exactly the reviewed actions, or fails.

```bash
tofu plan -out=p.tfplan       # review this
tofu show p.tfplan            # human-readable
tofu show -json p.tfplan      # for policy checks
tofu apply p.tfplan           # apply exactly that
```

---
## Exit codes and machine output

| `plan -detailed-exitcode` | Meaning |
|---|---|
| 0 | Success, no change |
| 1 | Error |
| 2 | Success, changes present |

`-json-into=events.json` writes JSON events to a file and keeps the normal output on screen.

::: notes
Under `set -e`, exit code 2 stops a shell script. Capture the code explicitly:

```bash
code=0
tofu plan -detailed-exitcode -out=p.tfplan || code=$?
```

`-json-into` (1.12) removes an old choice between readable logs and parsable logs in CI.
:::

---
## CLI configuration

- `~/.tofurc` or `TF_CLI_CONFIG_FILE`: mirrors, plugin cache, credentials
- `TF_PLUGIN_CACHE_DIR`: share provider packages between projects
- `TF_VAR_name`: input variable from the environment
- `TF_CLI_ARGS_plan`: extra arguments for one command
- `TF_IN_AUTOMATION=1`: quieter output for pipelines

> **Pitfall.** A saved plan can contain secrets. Handle it like state: encrypt it, limit access, delete it after use.

---
## Lab 04: verify, plan, apply

1. Download OpenTofu, verify the signature and the checksum, and install it.
2. Write a `terraform_data` resource with a variable and an output.
3. Save a plan, inspect its JSON, and apply it.
4. Make the plan stale on purpose and read the error.

```hcl include=labs/lab-04/solution/main.tofu block='resource "terraform_data" "release"'
```

Verify: `labs/lab-04/verify.sh`

::: notes
### Review questions

1. Your CI job runs `plan`, waits for approval, then runs `apply -auto-approve`. What can change in between?
2. Why does `sha256sum -c` alone not prove where a file comes from?
3. Which of these belong in Git: `.terraform/`, `.terraform.lock.hcl`, `terraform.tfvars`, `p.tfplan`?

### References

- [Installation](https://opentofu.org/docs/intro/install/)
- [CLI configuration file](https://opentofu.org/docs/cli/config/config-file/)
:::
