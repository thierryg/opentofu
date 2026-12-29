---
id: "D"
title: "Security checklist"
---
## Source

- Main branch protected, review required, including for CI files
- Source policy runs before `init` and `plan` on every pull request
- Modules pinned by commit or digest
- Policies stored in a repository that authors cannot change

## Dependencies

- OpenTofu binary verified by signature
- `.terraform.lock.hcl` committed, `-lockfile=readonly` in CI
- Providers come from an internal mirror, without a `direct` fallback
- Advisories for OpenTofu and the main providers are monitored

## Execution

- Plan and apply use different identities
- Credentials are short-lived and bound to exact OIDC claims
- Runners are disposable and have filtered egress
- Apply uses the approved plan, checked by digest

## State and secrets

- State and plan encrypted on the client, `enforced = true`
- One master key per state, recovery tested
- Backend keeps versions, restore tested
- New secrets use ephemeral values and write-only arguments
- Trace logs and plan JSON are never stored as public artifacts

## Operations

- Drift detection runs daily and alerts on its own failure
- Expensive objects protected by lifecycle **and** policy
- Break-glass access tested and monitored
- Recovery drills done twice a year
