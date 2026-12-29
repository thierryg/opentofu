---
id: "00"
title: "Introduction"
goal: "Know what the course covers, how it is organized, and how to prepare the workstation."
---
<!-- talk -->
## What this course teaches

- How OpenTofu turns configuration into a graph, a plan, and provider calls
- How to read, protect, encrypt, and repair state
- How to design modules and write a provider in Go
- How to deliver infrastructure changes through a pipeline you can defend
- How to apply all of this to embedded Linux build farms and hardware labs

::: notes
The course targets embedded Linux, platform, security, and DevSecOps engineers. It assumes Linux administration, Git, containers, networking, and basic TLS. Module 14 needs reading knowledge of Go. No OpenTofu or Terraform experience is required, but the pace assumes an experienced engineer.

The material extends the French workshop *OpenTofu: Le fork open source de Terraform* (LinuxMaine, May 2026), kept in `book/orig/`. The README maps each part of that workshop to a module here.
:::

---
## Course map

```mermaid D00.1 The five parts of the course and the two threads that connect them
flowchart LR
  P1["Part I<br/>Foundations<br/>M01-M06"] --> P2["Part II<br/>Graph and state<br/>M07-M10"]
  P2 --> P3["Part III<br/>Modules and providers<br/>M11-M14"]
  P3 --> P4["Part IV<br/>Quality and security<br/>M15-M19"]
  P4 --> P5["Part V<br/>Delivery and domains<br/>M20-M25"]
  P5 --> C["M26<br/>Capstone"]
  P2 -. "state threat model" .-> P4
  P3 -. "provider trust" .-> P4
```

---
## How each module works

- Slides carry the ideas. The handbook adds the explanations.
- Diagrams have an ID such as D07.2, and illustrations an ID such as I07.
- Each lab has a solution and a `verify.sh` script that proves it.
- **EXPERIMENTAL** marks features that can change in any release.

| Baseline | Version |
|---|---|
| OpenTofu | 1.13.14, released 2026-12-28 |
| libvirt provider | 0.9.9 |
| OpenBao | 2.7.4 |
| Checked on | 2026-12-29 |

::: notes
### Prepare the workstation

You need an x86-64 Linux machine with KVM, 4 cores, 16 GB of memory, 40 GB of free disk, Docker, and Python 3.11 or later.

```bash
make lab-check          # tools, KVM, Docker, disk space
make provider           # build the custom provider inside a container
make lab-reset LAB=07   # create work/lab-07 from its starting point
make test               # run every verification script
```

Labs 23 and 24 and the capstone create virtual machines on an isolated libvirt network. `labs/README.md` explains how to download and verify the base image.

### Security labs

Some examples are vulnerable on purpose and say so in their first line. Run them only in the lab. No lab needs a real credential or a cloud account.
:::
