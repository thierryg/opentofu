---
id: "02"
title: "OpenTofu project, license, and releases"
goal: "Have the facts needed for a tooling or legal decision."
part: 1
day: 1
duration: {lecture: 30, lab: 0}
---
<!-- talk -->
## From a license change to a fork

![D02.1 Project and release history](assets/d02-1-timeline.svg)

::: notes
HashiCorp released Terraform under the Mozilla Public License 2.0 (MPL 2.0) until version 1.5. In August 2023 it moved later versions to the Business Source License 1.1 (BSL). The community answered with a manifesto, then with a fork of the last MPL code base. The project joined the Linux Foundation in September 2023 and the Cloud Native Computing Foundation (CNCF) Sandbox in 2025. IBM completed its acquisition of HashiCorp in 2025.
:::

---
## What the licenses mean in practice

| | MPL 2.0 (OpenTofu) | BSL 1.1 (Terraform 1.6 and later) |
|---|---|---|
| Open source by the OSI definition | Yes | No, source available |
| Internal production use | Allowed | Allowed |
| Embedding in a competing product | Allowed, publish changed MPL files | Needs a commercial license |
| Change over time | None | Each version converts to MPL after 4 years |

::: notes
For most internal users, the BSL does not block daily work. It matters to vendors, integrators, and managed service providers whose offer could be read as competitive, and to organizations whose policy accepts only OSI-approved licenses. This table is engineering guidance, not legal advice.

Providers have their own licenses. Most, including the major cloud providers, remain under MPL 2.0 and work with both tools.
:::

---
## Governance

- Hosted by the Linux Foundation, CNCF Sandbox project
- A steering committee with members from several companies
- Public RFC process: significant changes start as a design document
- Experimental features need an opt-in and can change in patch releases

::: notes
The practical test of governance is whether an outside contributor can change the direction. OpenTofu merged state encryption, a request that had stayed open for years in the original project.
:::

---
<!-- talk -->
## Supported series

| Series | Released | Security support ends | Use here |
|---|---|---|---|
| 1.13 | 2026-09-30 | 2027-08-01 | Baseline, 1.13.14 |
| 1.12 | 2026-05-14 | 2027-02-01 | Minimum for the `language` block |
| 1.11 | 2025-12-09 | Ended 2026-08-01 | History only |

Three security releases of 1.13 shipped between December 17 and 28, 2026. Pin the version, and plan to move the pin often.

::: notes
Dates come from the changelog of each release branch. Recheck them before every delivery of this course:

- <https://github.com/opentofu/opentofu/blob/v1.13/CHANGELOG.md>
- <https://github.com/opentofu/opentofu/releases>
:::

---
## Upgrade decision

```mermaid D02.2 Upgrade decision by support window
flowchart LR
  S["New release available"] --> A{"Security advisory<br/>for your series?"}
  A -- yes --> P["Move to the latest patch now"]
  A -- no --> B{"Less than 90 days<br/>of support left?"}
  B -- no --> W["Stay, review monthly"]
  B -- yes --> C["Read upgrade notes"]
  C --> D["Copy the state<br/>plan with the new version"]
  D --> E{"Plan empty?"}
  E -- yes --> F["Upgrade CI first<br/>then workstations"]
  E -- no --> G["Explain every change<br/>before upgrading"]
```

::: notes
The state file records the version that wrote it, and an older version can refuse a newer state. Upgrade the pipeline and the workstations together, and keep a copy of the state from before the first apply.
:::

---
## Feature timeline

| Version | Features used in this course | Module |
|---|---|---|
| 1.7 | State encryption, provider functions, `removed`, `for_each` on `import` | 12, 13, 16 |
| 1.8 | Early evaluation, `.tofu` files | 05, 10 |
| 1.9 | `for_each` on providers, `-exclude` | 07, 13 |
| 1.10 | OCI registries, S3 native locking, external key providers, tracing | 10, 13, 16, 21 |
| 1.11 | Ephemeral resources, write-only attributes, `enabled` | 08, 17 |
| 1.12 | Dynamic `prevent_destroy`, `destroy = false`, `-json-into`, `language` | 04, 05, 08 |
| 1.13 | `convert`, `assume...`; experimental `-lint` and symbol libraries | 06, 11, 19 |

---
## Changes in 1.13 that break older material

- WinRM provisioners are gone. Use OpenSSH.
- `base64gzip` output changed. It decodes to the same bytes, but a resource that stores it can show an update or a replacement.
- 1.13 is the last series with official 32-bit builds (386 and arm).
- macOS 13 or later is required.

::: notes
The 32-bit change matters in embedded labs. A 32-bit ARM gateway cannot run official 1.14 packages. Run OpenTofu on a 64-bit host and manage the gateway remotely, or build the binary yourself.
:::

---
## Where providers and modules come from

- `hashicorp/random` is short for `registry.opentofu.org/hashicorp/random`.
- The OpenTofu registry is an index. Packages are downloaded from the release page of each provider.
- The registry records signing keys when authors submit them.
- Terraform resolves the same short name on a different registry.

::: notes
Because the two registries differ, the same short address can produce different lock file entries. Module 25 covers the effect on migrations.
:::

---
## Two tools that drift apart

- Only in OpenTofu: client-side state encryption, provider `for_each`, early evaluation in `backend`, `-exclude`, OCI distribution
- Only in Terraform: Stacks, actions blocks, `-minimal-refresh`, and features tied to the HCP Terraform platform
- Both have ephemeral values, `import` and `moved` blocks, and native tests. Terraform 1.15 and 1.16 added module source variables and `destroy = false`, which OpenTofu had first

> **Pitfall.** Assuming that the two tools stay interchangeable. Each release adds syntax that the other cannot read.

::: notes
A module that must serve both tools can put OpenTofu-only code in `.tofu` files. OpenTofu prefers `main.tofu` over `main.tf` in the same directory, and Terraform ignores `.tofu` files.

### Review questions

1. Your company sells an appliance that embeds an IaC engine. Which license question do you ask first?
2. Your series loses support in 40 days, and the plan with the next series is not empty. What do you do?
3. Why can a patch release break a configuration that uses an experiment?
:::
