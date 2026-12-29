# Infrastructure as Code with OpenTofu

**Internals, Security, and Delivery.** A technical course for embedded Linux, cybersecurity, and DevSecOps engineers.

The sources are Markdown files in `book/`. A Python 3 script converts them into three PDFs: a handbook, a slide deck, and a two-hour talk. Every lab has a script that proves its solution.

| I want to | Command |
|---|---|
| Build the PDFs in a container | `make pdf-docker` |
| Build the PDFs with local tools | `make pdf` |
| Check the workstation | `make lab-check` |
| Start a lab | `make lab-reset LAB=07` |
| Verify all labs | `make test` |
| Check links, IDs, tables, and snippets | `make docs-check` |

The PDFs are written to `build/`. Lab setup is described in [labs/README.md](labs/README.md).

## Contents

1. [Objectives and prerequisites](#1-objectives-and-prerequisites)
2. [Version baseline](#2-version-baseline)
3. [Course map and schedule](#3-course-map-and-schedule)
4. [Detailed module plan](#4-detailed-module-plan)
5. [Diagram and illustration catalog](#5-diagram-and-illustration-catalog)
6. [Lab platform](#6-lab-platform)
7. [Capstone](#7-capstone)
8. [Two-hour talk](#8-two-hour-talk)
9. [Repository layout](#9-repository-layout)
10. [Authoring conventions](#10-authoring-conventions)
11. [PDF toolchain](#11-pdf-toolchain)
12. [Relation to the French workshop](#12-relation-to-the-french-workshop)
13. [Verification status](#13-verification-status)
14. [References](#14-references)

## 1. Objectives and prerequisites

After the course, participants can:

- Explain how OpenTofu turns HCL into a dependency graph, a plan, and provider RPC calls
- Read a state file, recover from a damaged or stale one, and refactor without destroying resources
- Design versioned, tested modules with a stable interface
- Write, test, and distribute a custom provider in Go
- Encrypt state and plan files, rotate keys, and keep secrets out of both
- Threat-model an IaC pipeline and enforce controls at each trust boundary
- Run a gated CI/CD pipeline with short-lived credentials, policy checks, and drift detection
- Provision build and hardware-in-the-loop (HIL) infrastructure for embedded Linux
- Migrate a Terraform code base and know which steps cannot be undone

**Prerequisites**: Linux administration, Git, containers, networking, and basic TLS. Module 14 needs reading knowledge of Go. OpenTofu or Terraform experience is not required, but the pace assumes an experienced engineer.

**Workstation**: x86-64 Linux with KVM, 4 cores, 16 GB of memory, 40 GB of free disk, Docker, and Python 3.11 or later. Go is not needed, because the provider is built in a container.

## 2. Version baseline

Checked on 2026-12-29. Check again before each delivery.

| Series | Released | Security support ends | Use in this course |
|---|---|---|---|
| 1.13 | 2026-09-30 | 2027-08-01 | Baseline: **1.13.14** (2026-12-28, security release) |
| 1.12 | 2026-05-14 | 2027-02-01 | Minimum for the `language` block |
| 1.11 | 2025-12-09 | Ended 2026-08-01 | History only |
| 1.14 | Not released | | Will drop official 32-bit packages |

| Component | Version | Component | Version |
|---|---|---|---|
| libvirt provider | 0.9.9 | Conftest | 0.71.1 |
| OpenBao | 2.7.4 | OPA | 1.23.3 |
| PostgreSQL | 17 | ORAS | 1.5.0 |
| Zot | 2.1.24 | Mermaid CLI | 11.17.1 |

| Version | Features taught | Modules |
|---|---|---|
| 1.7 | State encryption, provider-defined functions, `removed`, `for_each` on `import` | 06, 12, 16 |
| 1.8 | Early evaluation, `.tofu` files | 05, 10 |
| 1.9 | `for_each` on providers, `-exclude` | 07, 13 |
| 1.10 | OCI distribution, native S3 locking, external key providers, tracing | 10, 11, 13, 16, 21 |
| 1.11 | Ephemeral resources, write-only arguments, `enabled` | 08, 17 |
| 1.12 | Dynamic `prevent_destroy`, `destroy = false`, `-json-into`, `language` block | 05, 08, 12 |
| 1.13 | `convert`, `assume...` functions; experimental linting and symbol libraries | 06, 11, 19 |

## 3. Course map and schedule

```mermaid
flowchart LR
  P1["Part I<br/>Foundations<br/>M01-M06"] --> P2["Part II<br/>Graph and state<br/>M07-M10"]
  P2 --> P3["Part III<br/>Modules and providers<br/>M11-M14"]
  P3 --> P4["Part IV<br/>Quality and security<br/>M15-M19"]
  P4 --> P5["Part V<br/>Delivery and domains<br/>M20-M25"]
  P5 --> C["M26<br/>Capstone"]
```

Times are in minutes and exclude breaks. `tools/check_docs.py --write` generates these tables from the sources.

<!-- generated:days -->
| Day | Modules | Lecture | Lab | Total |
|---|---|---|---|---|
| 1 | 01 to 06 | 230 min | 160 min | 390 min |
| 2 | 07 to 10 | 195 min | 195 min | 390 min |
| 3 | 11 to 14 | 165 min | 225 min | 390 min |
| 4 | 15 to 19 | 175 min | 215 min | 390 min |
| 5 | 20 to 26 | 170 min | 220 min | 390 min |
<!-- end -->

<!-- generated:modules -->
| Module | Title | Day | Lecture | Lab | Slides | Talk slides |
|---|---|---|---|---|---|---|
| 00 | [Introduction](book/00-introduction.md) | - | - | - | 3 | 1 |
| 01 | [IaC principles and tool landscape](book/01-iac-principles.md) | 1 | 40 | 0 | 9 | 1 |
| 02 | [OpenTofu project, license, and releases](book/02-project-and-releases.md) | 1 | 30 | 0 | 9 | 2 |
| 03 | [Architecture and plugin protocol](book/03-architecture.md) | 1 | 45 | 15 | 9 | 3 |
| 04 | [Verified installation and CLI workflow](book/04-install-and-workflow.md) | 1 | 30 | 45 | 9 | 1 |
| 05 | [HCL and the OpenTofu language](book/05-language.md) | 1 | 45 | 50 | 11 | - |
| 06 | [Types, expressions, functions, and unknown values](book/06-types-and-unknowns.md) | 1 | 40 | 50 | 12 | 2 |
| 07 | [Resource graph and plan/apply engine](book/07-graph-and-engine.md) | 2 | 60 | 40 | 13 | 4 |
| 08 | [Lifecycle and meta-arguments](book/08-lifecycle.md) | 2 | 40 | 50 | 9 | 1 |
| 09 | [State internals](book/09-state-internals.md) | 2 | 50 | 50 | 10 | 2 |
| 10 | [Backends, locking, and isolation](book/10-backends.md) | 2 | 45 | 55 | 12 | 1 |
| 11 | [Module design and versioning](book/11-module-design.md) | 3 | 45 | 60 | 13 | 1 |
| 12 | [Import, refactoring, and state surgery](book/12-import-and-refactoring.md) | 3 | 35 | 60 | 9 | 1 |
| 13 | [Provider configuration and distribution](book/13-provider-configuration.md) | 3 | 40 | 40 | 11 | 1 |
| 14 | [Writing a provider in Go](book/14-writing-a-provider.md) | 3 | 45 | 65 | 13 | 1 |
| 15 | [Testing strategy and tofu test](book/15-testing.md) | 4 | 40 | 55 | 9 | 1 |
| 16 | [State and plan encryption](book/16-encryption.md) | 4 | 35 | 50 | 12 | 4 |
| 17 | [Secrets, ephemeral values, and OpenBao](book/17-secrets.md) | 4 | 30 | 40 | 9 | 2 |
| 18 | [Threat model and supply chain security](book/18-supply-chain.md) | 4 | 40 | 30 | 13 | 3 |
| 19 | [Static analysis and policy as code](book/19-policy.md) | 4 | 30 | 40 | 11 | 1 |
| 20 | [CI/CD pipelines](book/20-pipelines.md) | 5 | 35 | 55 | 11 | 1 |
| 21 | [Drift, observability, and recovery](book/21-drift-and-recovery.md) | 5 | 25 | 30 | 9 | 1 |
| 22 | [Scaling and orchestration](book/22-scaling.md) | 5 | 30 | 0 | 6 | - |
| 23 | [Integration with images, Ansible, and Kubernetes](book/23-integration.md) | 5 | 20 | 25 | 8 | 1 |
| 24 | [Embedded Linux build farm and HIL labs](book/24-embedded.md) | 5 | 30 | 20 | 10 | 3 |
| 25 | [Migrating from Terraform](book/25-migration.md) | 5 | 20 | 20 | 8 | 1 |
| 26 | [Capstone](book/26-capstone.md) | 5 | 10 | 70 | 4 | - |
| | **Total** | | **935** | **1015** | **262** | **40** |
<!-- end -->

## 4. Detailed module plan

Each module follows the same order: concepts, internals, diagrams, pitfall, lab, review questions, references.

### Part I: Foundations (Day 1)

| Module | Goal | Main topics | Lab |
|---|---|---|---|
| 01 | Position OpenTofu among IaC tools | Imperative, declarative, convergent; desired, recorded, and actual state; tool comparison; where IaC fails | Classify real tasks |
| 02 | Give the facts for a tooling or legal decision | BSL and MPL, governance, release cadence, support windows, registry, divergence from Terraform | None |
| 03 | Follow a request from the CLI to a target API | Core, plugin handshake, mutual TLS, protocol 5 and 6, RPCs, provider privileges | Trace processes and sockets with `strace` |
| 04 | Install safely and use the workflow correctly | Checksums and signatures, `init`, saved plans, exit codes, JSON output, CLI configuration | Change a stack through a saved plan |
| 05 | Write correct and readable configuration | HCL syntax, block types, file precedence, `language` block, variables, early evaluation, custom checks | Generate a typed topology |
| 06 | Predict what the plan can and cannot know | Types, conversions, `for` and `dynamic`, known, unknown, null, sensitive, ephemeral, `convert`, `assume...` | Repair configurations that cannot be planned |

### Part II: Graph and state (Day 2)

| Module | Goal | Main topics | Lab |
|---|---|---|---|
| 07 | Read a plan as the result of a graph walk | Graph construction, parallelism, refresh, replacement reasons, targeting, partial failure, plan file | Interrupt an apply and resume it |
| 08 | Control creation, replacement, and removal | `count`, `for_each`, `enabled`, `create_before_destroy`, `prevent_destroy`, `destroy`, provisioners | Refactor from `count` to `for_each` |
| 09 | Read, protect, and repair state | Format v4, serial and lineage, schema upgrades, secrets in state, recovery | Repair a damaged state |
| 10 | Store and share state safely | Backend contract, S3 conditional writes, PostgreSQL locks, stale locks, isolation, contracts, bootstrap | Migrate a backend, race two applies, recover |

### Part III: Modules and providers (Day 3)

| Module | Goal | Main topics | Lab |
|---|---|---|---|
| 11 | Publish modules that teams can upgrade | Interfaces, dependency inversion, OCI distribution, semantic versions, deprecation, symbol libraries | Publish and upgrade over TLS |
| 12 | Adopt and reorganize live infrastructure | `import`, `moved`, `removed`, state splits, the acceptance rule | Refactor a brownfield without changes |
| 13 | Control which provider code runs | Lock file, provider `for_each`, mirrors, air gap, debugging | Offline mirror and tampering |
| 14 | Build a provider for an internal API | Schema, plan modifiers, polling, diagnostics, acceptance tests, distribution | Lease a board |

### Part IV: Quality and security (Day 4)

| Module | Goal | Main topics | Lab |
|---|---|---|---|
| 15 | Put each check at the cheapest level | Test pyramid, `tofu test`, mocks, overrides, mutation of tests | Contract tests |
| 16 | Encrypt without losing state | Key providers, envelope encryption, migration, rollover, enforcement, residual risks | Encrypt, roll over, replay |
| 17 | Keep secrets out of state, plans, and logs | Leak paths, ephemeral values, write-only arguments, leases, OIDC, SOPS | Prove the absence of a secret |
| 18 | Find and reduce the ways to abuse a pipeline | STRIDE, attack tree, `plan` as code execution, supply chain, SBOM, case study | Leak a canary, then stop it |
| 19 | Turn requirements into automated gates | Source and plan scanning, Rego, waivers with expiry, unknown values, policy tests | Gates that explain themselves |

### Part V: Delivery and domains (Day 5)

| Module | Goal | Main topics | Lab |
|---|---|---|---|
| 20 | Apply exactly what was reviewed | Stages and identities, plan artifact, apply before or after merge, concurrency, three forges | Attack your own pipeline |
| 21 | Detect divergence and recover | Scheduled detection, triage, OpenTelemetry, debugging, runbook, break-glass | Reconcile drift in two ways |
| 22 | Keep plans fast and teams independent | Split criteria, environments, repository layout, orchestrators, platform model | None |
| 23 | Define clean handoffs between tools | Packer and alternatives, cloud-init, Ansible inventory, Kubernetes and GitOps | Provision a VM, then harden it |
| 24 | Apply IaC around embedded targets | Yocto builders, sstate cache, LAVA and labgrid, reservations, isolation, CRA evidence | Builder with a persistent cache |
| 25 | Migrate with a rollback point | Compatibility review, cutover, registries, points of no return, fleets | Terraform to OpenTofu and back |
| 26 | Combine everything | Scenario, scoring, fault injection | Capstone |

### Appendices

[A: CLI](book/appendices/a-cli-reference.md), [B: functions](book/appendices/b-functions-reference.md), [C: troubleshooting](book/appendices/c-troubleshooting.md), [D: security checklist](book/appendices/d-security-checklist.md), [E: Terraform compatibility](book/appendices/e-terraform-compatibility.md), [F: cloud examples](book/appendices/f-cloud-examples.md), [G: glossary](book/appendices/g-glossary.md)

## 5. Diagram and illustration catalog

Diagram IDs are `Dmm.n` and illustration IDs are `Imm`, where `mm` is the module number.

<!-- generated:diagrams -->
36 flowchart, 21 sequence, 8 class, 7 object, 6 illustration, 6 state, 1 timeline. Total: 85.

| ID | Type | Subject |
|---|---|---|
| D00.1 | Flowchart | The five parts of the course and the two threads that connect them |
| I01 | Illustration | Which tool owns which layer, from hardware to application |
| D01.1 | Flowchart | Reconciliation compares desired, recorded, and actual state |
| D01.2 | Flowchart | Tool selection by the object that you need to manage |
| D02.1 | Timeline | Project and release history |
| D02.2 | Flowchart | Upgrade decision by support window |
| D03.1 | Flowchart | OpenTofu core, provider processes, and external systems |
| D03.2 | Sequence | Plugin handshake |
| D03.3 | Class | Main operations of the provider interface, protocol version 6 |
| D03.4 | Flowchart | Deployment view of a running plan |
| D04.1 | State | Working directory lifecycle |
| D04.2 | Sequence | Sequence of tofu init |
| D05.1 | Class | Language block model |
| D05.2 | Flowchart | Variable precedence, from weakest to strongest |
| D05.3 | Sequence | Evaluation phases |
| D06.1 | Class | Type hierarchy |
| D06.2 | State | Life of a computed value |
| D06.3 | Flowchart | Propagation of unknown, sensitive, and ephemeral marks |
| I07 | Illustration | Annotated plan output |
| D07.1 | Sequence | Sequence of a saved plan |
| D07.2 | Flowchart | Dependency graph of a builder with a persistent cache |
| D07.3 | Flowchart | Concurrent walk with parallelism 2 |
| D07.4 | Object | One resource across configuration, plan, and state (object diagram) |
| D07.5 | Flowchart | Partial failure and recovery |
| D07.6 | Sequence | Sequence of applying a saved plan |
| D08.1 | State | Resource instance states |
| D08.2 | Object | Removing the middle element: count compared with for_each (object diagram) |
| D08.3 | Sequence | Replacement with create_before_destroy |
| I09 | Illustration | Annotated state file |
| D09.1 | Class | State file schema, format version 4 |
| D09.2 | Object | State snapshot of Lab 09 (object diagram) |
| D09.3 | Sequence | How a push is accepted or refused |
| D09.4 | Flowchart | Recovery decision tree |
| D10.1 | Sequence | Locking serializes writers |
| D10.2 | Flowchart | Backend deployment with separate states and identities |
| D10.3 | Flowchart | State split criteria |
| D11.1 | Class | Module composition with dependency inversion |
| D11.2 | Object | Module instances and addresses (object diagram) |
| D11.3 | Flowchart | Classifying a module change |
| D12.1 | Flowchart | From hand-made infrastructure to managed infrastructure |
| D12.2 | Sequence | Moving one object to another state without touching it |
| D12.3 | Object | Addresses before and after the refactoring (object diagram) |
| D13.1 | Sequence | How init selects and verifies a provider |
| D13.2 | Flowchart | Air-gapped provider mirror |
| D13.3 | Object | Provider instances per hypervisor (object diagram) |
| D14.1 | Class | Provider framework types in the hil provider |
| D14.2 | Sequence | Asynchronous creation |
| D14.3 | State | HIL board reservation |
| D14.4 | Flowchart | Components of the provider repository |
| I15 | Illustration | Test levels with typical run time and cost |
| D15.1 | Sequence | Sequence of tofu test |
| D15.2 | Flowchart | Which level catches which defect |
| D16.1 | Class | Encryption configuration model |
| D16.2 | Sequence | One data key per write, wrapped by OpenBao Transit |
| D16.3 | State | From plaintext to enforced, then to a new key |
| D17.1 | Sequence | Open, renew, close |
| D17.2 | Flowchart | Secret propagation (data flow) |
| D17.3 | Flowchart | Mechanism selection |
| I18 | Illustration | Attack surface of an IaC pipeline |
| D18.1 | Flowchart | Data flow and trust boundaries |
| D18.2 | Flowchart | Ways to change production without approval |
| D18.3 | Sequence | A malicious pull request that never needs approval |
| D18.4 | Flowchart | Controls mapped to stages and frameworks |
| D19.1 | Flowchart | What each gate sees |
| D19.2 | Sequence | Plan evaluation |
| D19.3 | Class | Policy model used in the labs |
| D20.1 | Sequence | From pull request to apply |
| D20.2 | Flowchart | Pipeline stages and identities |
| D20.3 | State | Change request states |
| D21.1 | Flowchart | Revert, accept, or codify |
| D21.2 | Sequence | Detection and alert |
| D21.3 | Flowchart | First decisions in a state incident |
| D22.1 | Flowchart | Stack dependency graph |
| D22.2 | Flowchart | Multi-environment deployment layout |
| D22.3 | Flowchart | Orchestrator selection |
| D23.1 | Sequence | OpenTofu, cloud-init, and Ansible |
| D23.2 | Flowchart | Ownership boundaries |
| I24 | Illustration | HIL rack: power, serial, USB, and network paths |
| D24.1 | Flowchart | HIL lab deployment |
| D24.2 | Sequence | A CI job leases a board |
| D24.3 | Object | Rack r1 with boards, ports, and controller (object diagram) |
| D25.1 | Flowchart | Migration decision |
| D25.2 | Sequence | Migration sequence with a rollback window |
| D26.1 | Flowchart | Capstone target |
| D26.2 | Flowchart | Assessment path |
<!-- end -->

**Notation rules**

- Mermaid source stays in the Markdown file that uses it. Timelines and illustrations are hand-written SVG files in `book/assets/`.
- Object diagrams use Mermaid class notation with `instance : Type` headers and concrete values.
- Sequence diagrams number their messages.
- Trust boundaries use a dashed border. Color never carries meaning alone.

## 6. Lab platform

```mermaid
flowchart LR
  subgraph W["Workstation"]
    T["tofu, OPA, Conftest"]
    subgraph C["Containers"]
      PG["PostgreSQL<br/>state and locks"]
      BAO["OpenBao<br/>keys and secrets"]
      ZOT["Zot<br/>OCI registry"]
      HIL["Mock HIL API"]
      FJ["Forgejo"]
    end
    subgraph K["KVM and libvirt"]
      B["Builder VM"]
      H["Controller VM"]
    end
  end
  T --> PG
  T --> BAO
  T --> ZOT
  T --> HIL
  T --> B
  T --> H
```

| Need | Choice | Reason |
|---|---|---|
| State and locking | PostgreSQL | Real locks, no S3 emulation |
| Virtual machines | libvirt provider 0.9.9 | Close to embedded and on-premises environments |
| Keys and secrets | OpenBao | Native key provider for state encryption |
| Distribution | Zot | Small OCI registry with TLS |
| Boards | `labs/platform/hil-api/` | Asynchronous API that behaves like a lab controller |

**Platform rules**

- Every image is pinned by digest, and every provider by version.
- Each verification runs in a temporary directory and removes what it creates.
- Security labs run on a private network without real credentials.

## 7. Capstone

Deliver a secured embedded Linux build platform: one network state, one encrypted compute state, a builder and a controller VM from a tested module, a board reservation through the custom provider, a policy that protects the build cache, and recovery from an injected fault.

| Criterion | Weight |
|---|---|
| Correctness and an empty second plan | 25% |
| Security controls, no secret in state | 25% |
| Module interface and tests | 20% |
| Pipeline integrity | 15% |
| Fault recovery and explanation | 15% |

Start with `labs/capstone/scaffold/README.md`.

## 8. Two-hour talk

Slides marked `<!-- talk -->` form a separate deck: `make talk`.

| Block | Time | Source modules |
|---|---|---|
| Why OpenTofu, and what changed | 15 min | 00 to 06 |
| How plan and apply work | 25 min | 07, 08 |
| State, modules, and providers | 20 min | 09 to 15 |
| Demo: encrypted state and key rollover | 15 min | 16, 17 with `labs/lab-16/` |
| Threat model: plan is code execution | 20 min | 18 to 21 |
| Embedded build farm and HIL | 15 min | 23 to 25 |
| Questions | 10 min | |

## 9. Repository layout

```text
book/                 Course sources, one file per module
  appendices/         Reference material
  assets/             SVG illustrations
  orig/               Original French workshop, PDF
  other/              Local drafts, ignored by Git
labs/
  platform/           Shared functions, Compose stack, libvirt network, mock HIL API
  lab-03/ to lab-25/  start/, solution/, verify.sh
  capstone/           scaffold/, solution/, verify.sh
  cloud/              Validated examples for nine cloud platforms
modules/kvm-node/     Reusable VM module with tests
provider-hil/         Go provider for board reservations
policies/             Rego policies and unit tests
tools/
  md2pdf.py           Markdown to PDF
  check_docs.py       Consistency checks, generated tables
  themes/             Style sheets for handbook and slides
  Dockerfile          PDF toolchain image
build/                Generated PDFs, ignored by Git
```

## 10. Authoring conventions

- US English, active voice, present tense. Define an acronym at first use.
- One idea per slide.
- `---` separates slides. Handbook-only text goes into `::: notes` blocks that end with `:::`.
- New configuration uses `.tofu`. Module 25 also uses `.tf`.
- Mark experimental features with **EXPERIMENTAL**, and never require them in the capstone.
- Include lab code from the tested files: ```` ```hcl include=labs/lab-08/solution/main.tofu block='resource "x" "y"' ````
- Label every deliberately vulnerable example. Never print a real secret.

```yaml
---
id: "07"
title: "Resource graph and plan/apply engine"
goal: "Read a plan as the result of a graph walk."
part: 2
day: 2
duration: {lecture: 60, lab: 40}
---
```

## 11. PDF toolchain

```mermaid
flowchart LR
  A["Markdown and<br/>front matter"] --> B["markdown-it-py"]
  B --> C["Select slides<br/>and notes"]
  B --> D["Mermaid CLI<br/>SVG, cached by SHA-256"]
  C --> E["HTML, Pygments,<br/>theme"]
  D --> E
  E --> F["WeasyPrint"]
  F --> G["Detect overflow,<br/>shrink the slide"]
  G --> H["PDF"]
```

```bash
python3 -m venv .venv && .venv/bin/pip install -r tools/requirements.txt
npm install --prefix tools @mermaid-js/mermaid-cli@11.17.1     # or set MERMAID_CLI
.venv/bin/python tools/md2pdf.py --format handbook --output build/opentofu-handbook.pdf
.venv/bin/python tools/md2pdf.py --format slides --modules 07,09,16 --output build/extract.pdf
.venv/bin/python tools/md2pdf.py --format slides --talk --output build/opentofu-talk.pdf
.venv/bin/python tools/md2pdf.py --check
```

- `make pdf-docker` needs only Docker. It copies files in and out, so it also works on network file systems.
- A missing file, a broken link, or an invalid diagram stops the build with a file name and a line number.
- External programs run without a shell, and include paths cannot leave the repository.
- `SOURCE_DATE_EPOCH` sets the date in the output.
- Mermaid normally puts labels into HTML `foreignObject` elements, which WeasyPrint does not draw. The script disables `htmlLabels`.

## 12. Relation to the French workshop

The course extends *OpenTofu: Le fork open source de Terraform*, 139 slides, May 2026, in `book/orig/`.

| Original slides | Subject | Now in |
|---|---|---|
| 6 to 20 | Provisioning, IaC, history, comparison | 01, 02, 03 |
| 21 to 38 | Packer, virt-builder, Buildah | 23 |
| 39 to 49 | Lab, QEMU, cloud-init, installation, first project | 04, 23, `labs/README.md` |
| 50 to 68 | HCL syntax, types, expressions, functions | 05, 06, Appendix B |
| 69 to 73 | Providers, custom provider | 13, 14 |
| 74 to 80 | Variables, data sources, meta-arguments, checks | 05, 06, 08 |
| 81 to 94 | Modules, state, import, refactoring | 08 to 12 |
| 95 to 98 | State encryption, early evaluation | 05, 10, 16 |
| 99 to 112 | Cloud providers | Appendix F, `labs/cloud/` |
| 113 to 118 | Ansible, hardening | 23 |
| 119 to 127 | Secrets, debugging, tests, CI, environments, performance | 15, 17, 20, 21, 22 |
| 128 to 138 | Glossary, books, reference cards | Appendices A, C, G |

**Corrected on the way**

- S3 locking uses conditional writes through `use_lockfile`, not S3 Object Lock.
- Installation verifies a signature. It no longer pipes a downloaded script into a root shell.
- Trivy replaces tfsec, and Buildah or BuildKit replaces the archived kaniko.
- All versions are updated. Provider examples were rewritten for the current schemas.

## 13. Verification status

Checked on 2026-12-29 on one x86-64 Linux host.

| What | Result |
|---|---|
| Verification scripts for Labs 03 to 21, 23, 24, 25, and the capstone | Pass, 23 of 23 |
| Provider unit tests and acceptance test with OpenTofu 1.13.14 | Pass |
| Rego unit tests and `opa check --strict` | Pass |
| Cloud examples, `tofu init` and `tofu validate` with real providers | Pass, 9 of 9 |
| `check_docs.py`, including the syntax of every literal HCL snippet | Pass |

**Not tested**

- The Forgejo and GitLab workflow files have not run on a forge. Their scripts are tested by Lab 20.
- No cloud example has been applied to a real account.
- The course has not been delivered, so lecture and lab times are estimates. The capstone has not been timed with a participant.
- Literal snippets on the slides are checked for syntax and format, not executed. Snippets with a file name above them come from tested files.

**Differences from the first plan**

- The baseline moved from 1.13.12 to 1.13.14, a security release from 2026-12-28.
- Labs use Docker. Podman has not been tried.
- An appendix with nine cloud platforms replaces the planned AWS-only appendix with an emulator.
- Lab 20 tests the pipeline logic without a running forge, and Lab 21 uses a file instead of a VM.
- The case study in Module 18 repeats only what the HashiCorp bulletin states. The bulletin does not confirm the initial plan's description of how the attackers got in.

## 14. References

- [OpenTofu documentation](https://opentofu.org/docs/), [releases](https://github.com/opentofu/opentofu/releases), [blog](https://opentofu.org/blog/)
- [State and plan encryption](https://opentofu.org/docs/language/state/encryption/)
- [OCI registry support](https://opentofu.org/docs/cli/oci_registries/)
- [libvirt provider](https://github.com/dmacvicar/terraform-provider-libvirt)
- [OpenBao](https://openbao.org/docs/), [Zot](https://zotregistry.dev/), [Conftest](https://www.conftest.dev/)
- [HCSEC-2026-64](https://discuss.hashicorp.com/t/hcsec-2026-64-security-update-regarding-hashicorp-ci-systems-updated-december-17-2026/78844)
- [SLSA](https://slsa.dev/), [NIST SP 800-218](https://csrc.nist.gov/pubs/sp/800/218/final)
