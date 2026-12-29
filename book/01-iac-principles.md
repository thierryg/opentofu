---
id: "01"
title: "IaC principles and tool landscape"
goal: "Position OpenTofu precisely among infrastructure tools."
part: 1
day: 1
duration: {lecture: 40, lab: 0}
---
## Provisioning by hand does not scale

| By hand | As code |
|---|---|
| SSH sessions, one server at a time | One reviewed change, many targets |
| Documentation drifts from reality | The configuration is the documentation |
| "Who changed this?" has no answer | Git history answers it |
| Rebuilding takes days | Rebuilding is a pipeline run |

::: notes
Infrastructure as Code (IaC) describes infrastructure in versioned files and lets a tool make reality match them. The benefit is not typing less. It is that a change becomes a reviewable, testable, and repeatable artifact.
:::

---
<!-- talk -->
## Three descriptions of the same system

```mermaid D01.1 Reconciliation compares desired, recorded, and actual state
flowchart LR
  D["Desired state<br/>configuration in Git"] --> P{"Plan"}
  R[("Recorded state<br/>state file")] --> P
  A["Actual state<br/>target API"] -- "refresh" --> P
  P -- "difference" --> X["Actions<br/>create, update, delete"]
  X -- "apply" --> A
  X -- "record" --> R
```

- **Desired**: what you wrote
- **Recorded**: what OpenTofu created, and under which identity
- **Actual**: what the API reports now

::: notes
Most confusion about OpenTofu comes from forgetting one of the three. Comparing desired with actual state is not enough: without a record, the tool cannot tell an object that you removed from the configuration from an object that somebody else owns.
:::

---
## Imperative, declarative, convergent

- **Imperative**: list the steps. Shell scripts, ad hoc commands.
- **Declarative**: state the result. OpenTofu, CloudFormation.
- **Convergent**: ordered tasks, each one declarative. Ansible, Chef.

**Idempotence** is a property of one operation: running it twice equals running it once. **Reconciliation** is a process: observe, compare, act.

::: notes
An idempotent script can still be wrong. `mkdir -p /srv/a` is idempotent, but it never removes `/srv/b` after you delete that line from the script. Reconciliation needs a record of what the tool owns, and that record is the state file.
:::

---
## Three separate concerns

| Concern | Question | Typical tools |
|---|---|---|
| Image building | What is on the disk at first boot? | Packer, virt-builder, Yocto, Buildah |
| Provisioning | Which machines, networks, and accounts exist? | OpenTofu |
| Configuration | What runs inside a machine? | Ansible, Puppet, Salt |

OpenTofu builds the walls. Configuration tools furnish the rooms.

![I01 Which tool owns which layer, from hardware to application](assets/i01-layers.svg)

::: notes
One tool can reach into its neighbor's layer. OpenTofu can run shell commands through provisioners, and Ansible can create cloud servers. Each time, you lose what makes the tool strong: OpenTofu cannot plan the effect of a shell command, and Ansible does not record what it created.
:::

---
## Push, pull, and control loops

- **One-shot push**: OpenTofu and Ansible act when someone or something runs them.
- **Agent pull**: Puppet and Chef agents fetch their policy periodically.
- **Continuous control loop**: Kubernetes operators and Crossplane watch and correct all the time.

A one-shot tool leaves a window in which drift is invisible. Module 21 closes it with scheduled detection.

::: notes
A control loop is not strictly better. It corrects an emergency fix as eagerly as it corrects a mistake, and it needs a cluster that is itself infrastructure. One-shot tools give you a plan that a human can approve before anything changes.
:::

---
## How we got here

- 2005 Puppet, 2009 Chef, 2011 Salt, 2012 Ansible: configuration management
- 2011 CloudFormation: declarative provisioning for one vendor
- 2014 Terraform: declarative provisioning for any API
- 2018 Pulumi: general-purpose languages. Crossplane: Kubernetes resources
- 2023 Terraform changes its license, and OpenTofu starts as a fork

---
## Comparing provisioning tools

| Tool | Language | State | Scope | License |
|---|---|---|---|---|
| OpenTofu | HCL | File in a backend | Any provider | MPL 2.0 |
| Terraform | HCL | File in a backend | Any provider | BSL 1.1 |
| Pulumi | TypeScript, Python, Go... | Service or backend | Any provider | Apache 2.0 engine |
| CloudFormation | YAML, JSON | Managed by AWS | AWS | Proprietary service |
| Crossplane | Kubernetes YAML | Cluster etcd | Any provider | Apache 2.0 |
| Ansible | YAML | None | Hosts and APIs | GPL 3.0 |

---
## Choosing a tool

```mermaid D01.2 Tool selection by the object that you need to manage
flowchart TD
  Q1{"What do you manage?"} -- "disk content before boot" --> IMG["Image builder<br/>Packer, virt-builder, Yocto"]
  Q1 -- "packages and files in a running host" --> CM["Ansible or an agent"]
  Q1 -- "objects behind an API" --> Q2{"Continuous correction<br/>required?"}
  Q1 -- "firmware on a board" --> FW["Update framework<br/>RAUC, SWUpdate, Mender"]
  Q2 -- "yes, and a cluster exists" --> XP["Crossplane or an operator"]
  Q2 -- "no, reviewed changes" --> TF["OpenTofu"]
```

---
## Where IaC fails

- **Side channels**: a console click changes an object that code also manages.
- **Partial APIs**: an attribute can be set but never read back, so drift is invisible.
- **Hidden defaults**: the API fills in a value, and the next plan shows a change nobody made.
- **Shared ownership**: two tools manage one object and undo each other.

> **Pitfall.** Using OpenTofu as a remote shell through provisioners. The plan can only say that a command will run, never what it will do.

::: notes
### Review questions

1. A colleague deletes a resource block and runs an Ansible playbook that never mentions the object. What happens to the real object with each tool?
2. Why does a declarative tool without state need a naming or tagging convention?
3. Which of the three states is stale when a plan runs with `-refresh=false`?

### References

- [OpenTofu documentation: purpose of state](https://opentofu.org/docs/language/state/purpose/)
- Kief Morris, *Infrastructure as Code*, 3rd edition, O'Reilly
:::
