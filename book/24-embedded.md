---
id: "24"
title: "Embedded Linux build farm and HIL labs"
goal: "Apply IaC to the infrastructure around embedded targets."
part: 5
day: 5
duration: {lecture: 30, lab: 20}
---
<!-- talk -->
## What to manage, and what to leave alone

| OpenTofu manages | OpenTofu does not manage |
|---|---|
| Build VMs and their networks | Firmware flashing |
| Cache and artifact volumes | Power state of a board |
| Lab controllers, PXE and TFTP hosts | Test execution |
| Board **reservations** | Which image runs right now |

Rule: if the object changes several times per hour, or during a test, it does not belong in state.

---
<!-- talk -->
## Hardware-in-the-loop lab

```mermaid D24.1 HIL lab deployment
flowchart LR
  subgraph CI["CI network"]
    F["Forge and runner"]
    B["Yocto builder VM"]
    C[("sstate cache<br/>volume")]
    R["Artifact registry"]
  end
  subgraph LAB["Lab network"]
    H["HIL controller<br/>LAVA or labgrid"]
    X["TFTP, NFS"]
  end
  subgraph RACK["Isolated board network"]
    P["Power switch"]
    S["Serial server"]
    B1["imx8mp-01"]
    B2["visionfive2-01"]
  end
  F --> B
  B --- C
  B --> R
  F --> H
  R --> X
  H --> P
  H --> S
  P --- B1
  P --- B2
  S --- B1
  S --- B2
  X --> B1
  X --> B2
```

---
## The rack

![I24 HIL rack: power, serial, USB, and network paths](assets/i24-rack.svg)

---
## Yocto builders

| Resource | Starting point | Why |
|---|---|---|
| CPU | 16 or more threads | Parallel compile tasks |
| Memory | 2 GB per thread | Large C++ links |
| Build disk | 200 GB, fast NVMe | Many small files |
| Cache disk | 100 GB or more, persistent | sstate and downloads |

Measure your own build. These values are a first guess, not a benchmark result.

::: notes
Shared state (sstate) lets BitBake reuse the output of earlier builds. A warm cache can turn a build of several hours into one of several minutes, so the cache is the most valuable object in the farm. It also influences what you ship: a poisoned cache entry ends up in the firmware. Let only trusted jobs write to it, and give pull request builds read-only access.
:::

---
<!-- talk -->
## Separate the lifecycles

```hcl include=labs/lab-24/solution/main.tofu block='resource "libvirt_volume" "sstate_cache"'
```

> **Pitfall.** A builder replacement must never destroy its cache. The builder is cattle. The cache is not.

Lab 24 writes a marker to the cache, replaces the builder, and reads the marker from the new VM.

---
## A reservation as a resource

```mermaid D24.2 A CI job leases a board
sequenceDiagram
  autonumber
  participant J as CI job
  participant T as OpenTofu
  participant H as HIL controller
  participant B as Board
  J->>T: apply reservation stack
  T->>H: Reserve imx8mp-01
  H-->>T: Active, console URL
  T-->>J: Outputs
  J->>H: Flash image, run tests
  H->>B: Power cycle, boot over TFTP
  B-->>J: Serial log, results
  J->>T: destroy, always
  T->>H: Release
```

Add a time limit on the controller. If the job dies, the board must come back without OpenTofu.

---
## One rack as objects

```mermaid D24.3 Rack r1 with boards, ports, and controller (object diagram)
classDiagram
  class r["r1 : Rack"]
  class h["hil01 : Controller"] {
    api = "https://hil.lab.internal"
  }
  class p["pdu1 : PowerSwitch"] {
    ports = 8
  }
  class b1["imx8mp-01 : Board"] {
    arch = "arm64"
    power_port = 1
    console = 4001
  }
  class b2["visionfive2-01 : Board"] {
    arch = "riscv64"
    power_port = 3
    console = 4003
  }
  class v["rsv-1f2e : Reservation"] {
    owner = "otlab24-builder-g1"
    status = "active"
  }
  r *-- h
  r *-- p
  r *-- b1
  r *-- b2
  p --> b1 : powers
  p --> b2 : powers
  v --> b1 : leases
```

---
## Passthrough and isolation

- **USB and serial** devices belong to the controller VM. Match them by serial number, not by bus address, which changes after a replug.
- Boards run untrusted, half-finished firmware. Put them on a network with no route to the CI network.
- The controller is the only bridge. It serves TFTP and NFS and exposes an API.
- 32-bit ARM gateways: manage them from outside. 1.13 is the last series with official builds for them.

---
## Evidence for regulated products

- The commit, the lock file, and the module digests describe the build environment exactly.
- The approved plan shows who changed it, when, and why.
- Rebuilding the farm from Git demonstrates reproducibility.

This supports the secure development requirements of IEC 62443-4-1 and the technical documentation required by the EU Cyber Resilience Act (CRA). It does not replace either assessment.

::: notes
The CRA entered into force in December 2024. Reporting obligations started on September 11, 2026, and most requirements apply from December 11, 2027. Ask your compliance team how your product is classified before you rely on this summary.
:::

---
## Lab 24: a builder and a board

1. Deploy a builder with a separate cache volume and reserve a simulated board.
2. Write a marker to the cache.
3. Rebuild the builder and find the marker again.
4. Try to destroy the cache.

Verify: `labs/lab-24/verify.sh`

::: notes
### Lessons from building this lab

- On hosts with AppArmor, attach disks by **file path**. With pool and volume names, libvirt does not add the backing image to the profile, and QEMU gets "Permission denied".
- The base image needs mode `0644`. The provider creates volumes with `0600`.
- The Debian cloud kernel has no AHCI driver. Attach the cloud-init seed as a virtio disk, not as a SATA CD-ROM.
- The provider plans in-place updates of volumes, then refuses them. Use `-replace`.

### Review questions

1. Why is a board reservation a good resource, and a board's power state a bad one?
2. Who may write to the sstate cache?
3. The controller VM is destroyed. What happens to active reservations?

### References

- [Yocto Project: shared state](https://docs.yoctoproject.org/overview-manual/concepts.html#shared-state-cache)
- [LAVA](https://docs.lavasoftware.org/lava/) and [labgrid](https://labgrid.readthedocs.io/)
:::
