---
id: "23"
title: "Integration with images, Ansible, and Kubernetes"
goal: "Define clean handoffs between tools."
part: 5
day: 5
duration: {lecture: 20, lab: 25}
---
## Golden image or first-boot configuration?

| | Golden image | First boot |
|---|---|---|
| Time to ready | Seconds | Minutes |
| Change a package | Rebuild and replace | Run again |
| Needs network at boot | No | Usually |
| Reproducible | High | Depends on mirrors |

Put slow and common parts in the image. Put identity, keys, and addresses in first boot.

---
## Building images

| Tool | License | Output | Best at |
|---|---|---|---|
| Packer | BSL 1.1 | qcow2, AMI, OCI | One template, many clouds |
| virt-builder | GPL | qcow2, raw | Fast changes to a base image, no boot |
| diskimage-builder | Apache 2.0 | qcow2, raw | OpenStack images |
| mkosi | LGPL | Disk, UKI | Signed, minimal OS images |
| Yocto, Buildroot | Open source mix | Firmware | Embedded targets |
| Buildah, BuildKit | Apache 2.0 | OCI | Containers without a daemon |

::: notes
The kaniko repository is archived. Move existing kaniko jobs to Buildah or BuildKit.

A minimal virt-builder example:

```bash
virt-builder debian-12 --size 8G --format qcow2 --output web.qcow2 \
  --install nginx --run-command 'systemctl enable nginx' \
  --root-password disabled --ssh-inject root:file:lab.pub
```

And the same service as an OCI image with Buildah:

```bash
ctr=$(buildah from debian:12-slim)
buildah run "$ctr" -- sh -c 'apt-get update && apt-get install -y nginx'
buildah config --port 80 --cmd 'nginx -g "daemon off;"' "$ctr"
buildah commit "$ctr" registry.lab/web:1.0
```
:::

---
<!-- talk -->
## The handoff

```mermaid D23.1 OpenTofu, cloud-init, and Ansible
sequenceDiagram
  autonumber
  participant T as OpenTofu
  participant L as libvirt
  participant V as VM
  participant A as Ansible
  T->>L: Volumes, seed, domain
  L->>V: Boot
  V->>V: cloud-init: user, key, address
  T-->>A: Inventory from outputs
  A->>V: Wait: cloud-init status --wait
  V-->>A: done
  A->>V: Harden, install, configure
  A->>V: Second run: changed=0
```

---
## Ready means configured, not reachable

- An open SSH port says that the daemon runs. cloud-init may still be writing files.
- `cloud-init status --wait` returns when first boot is complete.
- Give the wait a timeout, and collect `/var/log/cloud-init-output.log` when it fails.

---
## From outputs to inventory

```hcl include=labs/lab-23/solution/main.tofu block='output "ansible_inventory"'
```

| Method | Good | Bad |
|---|---|---|
| Generated file | Simple, explicit | Stale after a change |
| Dynamic inventory from state | Always current | Ansible reads the **whole** state |
| Inventory from the cloud API | Independent of OpenTofu | Needs tags and permissions |

::: notes
The `cloud.terraform` collection reads a state directly. This gives the Ansible host every secret in that state, and it fails with encrypted state unless it calls `tofu` with the key. A generated inventory exposes only what you choose.
:::

---
## Who owns what

```mermaid D23.2 Ownership boundaries
flowchart LR
  subgraph T["OpenTofu"]
    A["VMs, networks, volumes"]
    B["Cluster, node pools"]
  end
  subgraph AN["Ansible"]
    C["Packages, users, services"]
  end
  subgraph G["GitOps controller"]
    D["Workloads, namespaces"]
  end
  A -- "inventory" --> C
  B -- "kubeconfig reference" --> D
```

Each object has exactly one owner. If two tools write the same attribute, they undo each other forever.

---
## Kubernetes

- OpenTofu creates the cluster, its network, and its node pools.
- It installs the GitOps controller once, and then stops.
- Argo CD or Flux owns everything inside the cluster.

> **Pitfall.** One state that creates a cluster **and** configures the `kubernetes` provider from it. On the first plan, the endpoint is unknown. On a cluster replacement, the provider loses its target. Use two stacks.

---
## Lab 23: provision, then harden

1. Create a VM with `kvm-node` and wait for cloud-init.
2. Generate the inventory from an output.
3. Harden SSH and the kernel network settings with Ansible.
4. Prove that both tools are idempotent and do not disturb each other.

Verify: `labs/lab-23/verify.sh`

::: notes
### Review questions

1. Ansible adds a second disk mount that OpenTofu also manages. Who wins?
2. When is a pull model, such as `ansible-pull`, better than a push?
3. A golden image is three months old. What does that mean for vulnerabilities, and who notices?

### References

- [cloud-init documentation](https://cloudinit.readthedocs.io/)
- [Ansible documentation](https://docs.ansible.com/)
:::
