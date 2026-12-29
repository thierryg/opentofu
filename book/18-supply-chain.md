---
id: "18"
title: "Threat model and supply chain security"
goal: "Identify and reduce the ways an IaC pipeline can be abused."
part: 4
day: 4
duration: {lecture: 40, lab: 30}
---
<!-- talk -->
## What an attacker wants

- **Write credentials**: change or destroy everything in one run
- **State**: a map of the infrastructure plus its secrets
- **Signing keys and module repositories**: reach every consumer
- **Runners**: a foothold inside the network, with rotating credentials

An IaC pipeline is often the most privileged system in the company.

---
## Attack surface

![I18 Attack surface of an IaC pipeline](assets/i18-attack-surface.svg)

---
## Trust boundaries

```mermaid D18.1 Data flow and trust boundaries
flowchart LR
  subgraph Z1["Developer zone"]
    DEV["Workstation"]
  end
  subgraph Z2["Forge"]
    GIT["Repository"]
  end
  subgraph Z3["Runner zone"]
    PLAN["Plan job"]
    APPLY["Apply job"]
  end
  subgraph Z4["Third parties"]
    REG["Registries"]
  end
  subgraph Z5["Production"]
    ST[("State")]
    API["Target APIs"]
    KEY["OpenBao"]
  end
  DEV -- "1 push" --> GIT
  GIT -- "2 untrusted code" --> PLAN
  REG -- "3 executables" --> PLAN
  REG -- "3 executables" --> APPLY
  PLAN -- "4 plan artifact" --> APPLY
  PLAN -- "5 read" --> ST
  APPLY -- "6 write" --> API
  KEY -- "7 credentials" --> APPLY
  style Z1 stroke-dasharray: 6 4
  style Z2 stroke-dasharray: 6 4
  style Z3 stroke-dasharray: 6 4
  style Z4 stroke-dasharray: 6 4
  style Z5 stroke-dasharray: 6 4
```

---
## STRIDE by boundary

| Boundary | Main threat | Control |
|---|---|---|
| 1 Push | Spoofed author | Signed commits, protected branches |
| 2 Pull request to runner | Code execution with secrets | Isolated runner, no write role |
| 3 Registry to runner | Tampered executable | Lock file, mirror, signatures |
| 4 Plan to apply | Swapped artifact | Digest in the approval, encryption |
| 5 State read | Information disclosure | Client-side encryption, narrow roles |
| 6 API write | Elevation of privilege | Short-lived role per stack |
| 7 Credentials | Reuse of a stolen token | OIDC claims, short TTL |

---
<!-- talk -->
## `plan` is code execution

```mermaid D18.3 A malicious pull request that never needs approval
sequenceDiagram
  autonumber
  participant X as Attacker
  participant G as Forge
  participant R as Plan runner
  participant S as Attacker server
  X->>G: Pull request adds a data source
  G->>R: Start the plan job
  R->>R: init downloads providers
  R->>R: plan runs the external program
  R->>S: Environment, cloud token, state
  Note over X,S: No review, no approval, no apply
  R-->>G: Plan: no changes
```

Providers, `external` and `http` data sources all run during the plan.

---
## The demonstration

```hcl include=labs/lab-18/start/main.tofu block='data "external" "version"'
```

It looks like a version lookup. Lab 18 shows a canary value leave the runner while the plan reports nothing unusual.

---
## Attack tree

```mermaid D18.2 Ways to change production without approval
flowchart LR
  G["Change production<br/>without approval"] --> A["Steal write<br/>credentials"]
  G --> B["Run code in<br/>the apply job"]
  G --> C["Swap the<br/>approved plan"]
  A --> A1["Plan job holds<br/>the write role"]
  A --> A2["Long-lived key<br/>in CI variables"]
  A --> A3["Secret in state"]
  B --> B1["Compromised provider"]
  B --> B2["Moved module tag"]
  B --> B3["Shared, dirty runner"]
  C --> C1["Writable artifact store"]
  C --> C2["Plan again in apply"]
```

---
## Supply chain attacks on dependencies

- **Moved tag**: `?ref=v1.2.0` now points to other code. Pin a commit or a digest.
- **Look-alike names**: `hashic0rp/aws`. Use an allowlist of provider sources.
- **Dependency confusion**: a public module takes the name of an internal one. Use full addresses with a hostname.
- **Compromised release**: the signature is valid because the publisher was breached. Wait before you adopt a release, and watch advisories.

---
<!-- talk -->
## Controls that work

```mermaid D18.4 Controls mapped to stages and frameworks
flowchart LR
  A["Source policy,<br/>protected branches"] --> B["Read-only lock file,<br/>internal mirror"]
  B --> C["Disposable runner,<br/>filtered egress,<br/>separate roles"]
  C --> D["Approved digest,<br/>audit log"]
  A -.- FA["SSDF PW, PS"]
  B -.- FB["SLSA dependencies"]
  C -.- FC["CIS hardening"]
  D -.- FD["SSDF RV,<br/>IEC 62443-4-1"]
```

::: notes
The mapping is a starting point for discussion with your compliance team, not a certification claim.

An SBOM for infrastructure lists providers with their hashes, modules with their commits, and the OpenTofu version. The lock file already contains the first part. Produce the rest in CI from `.terraform/modules/modules.json`.
:::

---
## Isolate the runner

- One job, one disposable VM or container. Nothing survives, including the provider cache.
- Outbound traffic goes through a proxy with an allowlist: internal mirror, state backend, target API.
- Block the metadata service of the host cloud. It hands out the runner's own identity.
- Separate runner pools for pull requests and for protected branches.
- Never mount the Docker socket. It gives root on the host.

---
## Know what you run: SBOM and provenance

```bash
jq -r '.Modules[] | [.Key, .Source, .Version // "-"] | @tsv' .terraform/modules/modules.json
grep -E '^provider|version|h1:' .terraform.lock.hcl
```

- A software bill of materials (SBOM) for a stack lists the OpenTofu version, providers with hashes, and modules with commits.
- **Provenance** adds who built an artifact, from which source, and on which system.
- Store both with the plan. After an advisory, one search shows which stacks are affected.

---
## Case study: HCSEC-2026-64

| Date (UTC) | HashiCorp statement |
|---|---|
| Dec 5, 2026 | Malicious activity detected in internal CI. Internal automation credentials exposed |
| Dec 7 | First bulletin. Advice: pin dependencies, pause automated upgrades |
| Dec 9 | Unauthorized access in the HCP Terraform environment. Service suspended |
| Dec 15 | Service restored, with auto-apply turned off on all workspaces |
| Dec 17 | Investigation of customer data access complete. Customer API tokens were used within their existing permissions |

HashiCorp reported **no evidence** that published releases or signing keys were compromised.

::: notes
The bulletin does not cover community and partner providers, which it calls out of scope. Some press reports describe the initial access in more detail. This course repeats only what the bulletin states. Read it again before every session, because it has already been updated several times:

- [HCSEC-2026-64](https://discuss.hashicorp.com/t/hcsec-2026-64-security-update-regarding-hashicorp-ci-systems-updated-december-17-2026/78844), last read 2026-12-29

### Discussion

1. Your pipeline depends on a hosted service that stops for six days. How do you apply an urgent change?
2. Which of your tokens would still work today if an attacker had copied them on December 5?
3. Would a provider mirror with a delay of seven days have helped? What does the delay cost you when the release is a security fix?
4. Auto-apply came back turned off. Why is that a sensible default after an incident?
:::

---
## Lab 18: leak a canary, then stop it

1. Run the plan in a container on a network with a listener. Find the canary in the listener's log.
2. Reject the pull request with `policies/source.rego`, before planning.
3. Run the plan without network access.

> Isolated lab only. The program sends a fixed canary to a container on a private Docker network.

Verify: `labs/lab-18/verify.sh`

::: notes
A plan job without any network cannot refresh a cloud account. In production, allow only the API endpoints that you need, through a proxy that logs, and resolve providers from the internal mirror.

> **Pitfall.** Giving pull request jobs the same credentials as the apply job.

### Review questions

1. The source policy blocks `external`. Name two other ways to run code during a plan.
2. Where is the trust anchor for provider integrity?
3. Which control still works if the forge itself is compromised?

### References

- [SLSA](https://slsa.dev/)
- [NIST SP 800-218, SSDF](https://csrc.nist.gov/pubs/sp/800/218/final)
:::
