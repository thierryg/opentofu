# Labs

Each lab has a `verify.sh` script that runs the complete exercise in a temporary directory, checks the result, and removes everything it created. Some labs also have a `start/` directory. The `solution/` directory contains the reference answer.

```bash
make lab-check                       # check the workstation
make lab-reset LAB=07                # copy the starting point to work/lab-07
labs/lab-07/verify.sh                # run one verification
make test                            # run all of them, six at a time
make test LABS="lab-07 lab-16"       # run some of them
```

`KEEP_WORK=1` keeps the temporary directory after a run. `TOFU=/path/to/tofu` selects another binary.

## What each lab needs

All labs need `tofu` 1.13.14 or later, `jq`, `curl`, and Bash. The first run downloads providers and container images.

| Lab | Subject | Also needs |
|---|---|---|
| 03 | Watch the core and provider processes | `strace` |
| 04 | Change a stack through a saved plan | |
| 05 | Generate configuration from typed data | |
| 06 | Fix plans that fail on unknown values | |
| 07 | Read the graph, interrupt an apply | |
| 08 | Refactor from `count` to `for_each` | |
| 09 | State surgery and recovery | |
| 10 | Remote state, locking, failure | Docker |
| 11 | Publish a module to an OCI registry | Docker, `oras` |
| 12 | Import, move, and split | |
| 13 | Offline provider mirror | Docker, `oras` |
| 14 | A Go provider for a board reservation | Docker, `make provider` |
| 15 | Contract tests with mocks | |
| 16 | Encryption, rollover, replay | Docker |
| 17 | Secrets that never reach the state | Docker |
| 18 | A malicious plan, contained | Docker, `conftest` |
| 19 | Policy with waivers | `opa`, `conftest` |
| 20 | Apply exactly what was approved | `conftest` |
| 21 | Detect and reconcile drift | |
| 23 | VM, inventory, hardening | KVM, libvirt, `ansible-playbook` |
| 24 | Build farm with a persistent cache | KVM, libvirt, Docker, `make provider` |
| 25 | Terraform to OpenTofu and back | Terraform 1.5.7 |
| capstone | The complete platform | KVM, libvirt, Docker, `conftest`, `make provider` |

Modules 01 and 02 have paper exercises. Module 22 has no lab.

## Terraform for Lab 25

Download Terraform 1.5.7, the last release under MPL 2.0, from <https://releases.hashicorp.com/terraform/1.5.7/>. Check its SHA-256 sum, then set `TERRAFORM=/path/to/terraform`.

## Base image for the VM labs

```bash
url=https://cloud.debian.org/images/cloud/bookworm/latest
img=debian-12-genericcloud-amd64.qcow2
curl -fLO "$url/$img"
curl -fsSL "$url/SHA512SUMS" | grep " $img\$" | sha512sum -c -
export LAB_BASE_IMAGE=$PWD/$img
```

Your user needs access to `qemu:///system`, usually through the `libvirt` group.

Each VM lab creates its own network, storage pool, and machines with the prefix `otlab`, then destroys them. To look for leftovers after a crash:

```bash
virsh -c qemu:///system list --all --name | grep otlab
virsh -c qemu:///system net-list --all --name | grep otlab
virsh -c qemu:///system pool-list --all --name | grep otlab
```

## Long-running services

`make lab-up` starts PostgreSQL, OpenBao, Forgejo, and the mock HIL controller on loopback ports, for demonstrations. The verification scripts do not need them. `make lab-down` removes the containers and their data. All passwords and tokens in `labs/platform/compose.yaml` are lab values. Never reuse them.

## Safety

- Lab 18 contains a program that leaks a fixed canary to a container on a private Docker network. Run it only as described.
- The labs never need a cloud account. `labs/cloud/` contains examples that are validated, not applied.
