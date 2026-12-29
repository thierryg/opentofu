---
id: "13"
title: "Provider configuration and distribution"
goal: "Control which provider code runs, and with which identity."
part: 3
day: 3
duration: {lecture: 40, lab: 40}
---
## Addresses and versions

```hcl
terraform {
  required_providers {
    libvirt = {
      source  = "dmacvicar/libvirt" # registry.opentofu.org/dmacvicar/libvirt
      version = "~> 0.9.9"          # >= 0.9.9, < 0.10.0
    }
  }
}
```

- Reusable modules set a **minimum** version. Root modules set a tight range.
- The lock file records the exact choice.

::: notes
`dmacvicar/libvirt` 0.9 is a rewrite. Its schema follows the libvirt XML, so every example written for 0.7 or 0.8 fails. A `0.x` provider can break its interface in a minor release, so pin the minor version.
:::

---
## Provider landscape

| Family | Examples |
|---|---|
| Hyperscalers | `hashicorp/aws`, `hashicorp/google`, `hashicorp/azurerm` |
| European clouds | `ovh/ovh`, `scaleway/scaleway`, `hetznercloud/hcloud` |
| On-premises | `dmacvicar/libvirt`, `terraform-provider-openstack/openstack` |
| Network and DNS | `cloudflare/cloudflare` |
| Secrets | `hashicorp/vault`, also used with OpenBao |
| Utilities | `hashicorp/random`, `hashicorp/tls`, `hashicorp/local` |

Appendix F contains one minimal example per cloud.

---
## One provider, several targets

```hcl
variable "hypervisors" {
  type    = map(string)
  default = { rack1 = "qemu+ssh://ops@rack1/system", rack2 = "qemu+ssh://ops@rack2/system" }
}

provider "libvirt" {
  alias    = "by_host"
  for_each = var.hypervisors
  uri      = each.value
}

resource "libvirt_network" "lab" {
  for_each = var.hypervisors
  provider = libvirt.by_host[each.key]
  name     = "lab"
}
```

---
## Provider instances

```mermaid D13.3 Provider instances per hypervisor (object diagram)
classDiagram
  class p1["by_host['rack1'] : ProviderInstance"] {
    uri = "qemu+ssh://ops@rack1/system"
  }
  class p2["by_host['rack2'] : ProviderInstance"] {
    uri = "qemu+ssh://ops@rack2/system"
  }
  class n1["lab['rack1'] : ResourceInstance"] {
    provider = by_host["rack1"]
  }
  class n2["lab['rack2'] : ResourceInstance"] {
    provider = by_host["rack2"]
  }
  p1 <-- n1 : managed by
  p2 <-- n2 : managed by
```

> **Pitfall.** Removing `rack2` from the map removes the provider instance **and** its resources in one step. Nothing is left to destroy them with. Remove the resources first, apply, then remove the provider.

::: notes
Use two variables, or one map with an `active` flag: resources iterate over active hypervisors, and the provider iterates over all of them. To retire a host, set `active = false`, apply, then delete the entry.
:::

---
<!-- talk -->
## Resolution and verification

```mermaid D13.1 How init selects and verifies a provider
sequenceDiagram
  autonumber
  participant T as tofu init
  participant L as Lock file
  participant R as Registry
  participant D as Package host
  T->>L: Version and hashes already recorded?
  T->>R: Versions of dmacvicar/libvirt
  R-->>T: List, checksums URL, signing keys
  T->>D: Download ZIP
  D-->>T: Package
  T->>T: Verify signature on the checksum file
  alt Hash is in the lock file
    T->>T: Install
  else Hash differs
    T-->>T: Stop, checksum mismatch
  else New provider
    T->>L: Record hashes, trust on first use
  end
```

---
## The lock file

```text
provider "registry.opentofu.org/hashicorp/random" {
  version     = "3.9.1"
  constraints = "~> 3.9"
  hashes = [
    "h1:...",   # content of the package, any mirror
    "zh:...",   # SHA-256 of one official ZIP file
  ]
}
```

- Commit it. Review its changes like code.
- Add every platform that you use: `tofu providers lock -platform=linux_amd64 -platform=linux_arm64`
- In CI: `tofu init -lockfile=readonly`

::: notes
Without the ARM64 hash, the first engineer on an ARM laptop, or the first ARM runner, gets a checksum error or silently extends the file. Since 1.12, `init` records hashes for more platforms when the registry provides them.
:::

---
## Mirrors

| Type | Transport | Use |
|---|---|---|
| `filesystem_mirror` | Directory | Images, development |
| `network_mirror` | HTTPS | Artifact manager |
| `oci_mirror` | OCI registry | Reuse the container registry |
| `direct` | Origin registry | Default |

```mermaid D13.2 Air-gapped provider mirror
flowchart LR
  subgraph CON["Connected zone"]
    REG["registry.opentofu.org"] --> DL["Download, verify,<br/>scan, approve"]
  end
  DL -- "one-way transfer" --> ZOT
  subgraph AIR["Isolated zone"]
    ZOT["Internal OCI registry"] --> CI["Runners<br/>init -lockfile=readonly"]
    ZOT --> WS["Workstations"]
  end
```

---
## Configure the mirror

```text
provider_installation {
  oci_mirror {
    repository_template = "registry.lab/tofu/${namespace}/${type}"
    include             = ["registry.opentofu.org/*/*"]
  }
}
```

No `direct` block means no fallback. A provider that is missing from the mirror fails instead of coming from the Internet.

::: notes
The mirror does not need to be trusted for integrity. In Lab 13, we replace a package in the mirror with a modified one that has the same version. `init` refuses it, because the hash in the lock file does not match. The lock file is the trust anchor, so protect the repository that contains it.
:::

---
## Develop and debug

- `dev_overrides` in the CLI configuration runs a local build and skips version checks.
- A provider started with `-debug` prints `TF_REATTACH_PROVIDERS`. Export it, and `tofu` uses that process, with your debugger attached.
- `TF_LOG_PROVIDER=trace` logs only the provider.

---
## Identity

- Prefer environment variables or workload identity over arguments in a `provider` block.
- Give plan and apply **different** identities.
- One provider configuration, one account, one blast radius.

---
## Lab 13: an offline mirror

1. Lock `random` for two platforms and download its package.
2. Push it to a local OCI registry with the mirror layout.
3. Initialize with every other source blocked.
4. Tamper with the package and watch `init` refuse it.

Verify: `labs/lab-13/verify.sh`

::: notes
### Review questions

1. What does "trust on first use" mean for a new provider in a pull request?
2. Your lock file contains only `zh:` hashes, and a colleague uses a filesystem mirror. What can go wrong?
3. Why is `-lockfile=readonly` a security control and not only a hygiene rule?

### References

- [Dependency lock file](https://opentofu.org/docs/language/files/dependency-lock/)
- [Provider installation](https://opentofu.org/docs/cli/config/config-file/#provider-installation)
- [Provider mirrors in OCI registries](https://opentofu.org/docs/cli/oci_registries/provider-mirror/)
:::
