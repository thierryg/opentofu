---
id: "11"
title: "Module design and versioning"
goal: "Publish modules that other teams can upgrade safely."
part: 3
day: 3
duration: {lecture: 45, lab: 60}
---
## Three roles

- **Root module**: where you run `tofu`. It owns the backend and the provider configurations.
- **Child module**: a reusable part with a stable interface.
- **Composition module**: connects several child modules and adds no resource of its own.

```mermaid D11.1 Module composition with dependency inversion
classDiagram
  direction LR
  class Root {
    +backend
    +provider libvirt
  }
  class NetworkStack {
    +contract : output
  }
  class KvmNode {
    +name
    +network : object
    +size : object
    +data_volume_paths
    +address : output
  }
  class CacheVolume {
    +prevent_destroy
  }
  Root --> KvmNode : passes values
  Root --> CacheVolume : owns
  NetworkStack ..> Root : contract
  KvmNode ..> CacheVolume : receives a path
```

::: notes
Dependency inversion means that a module receives what it needs instead of looking it up. `kvm-node` never creates a network and never searches for one. The caller passes it. The module works in a lab, in production, and in a test with a mocked provider.
:::

---
## Interface design

```hcl include=modules/kvm-node/variables.tofu block='variable "size"'
```

- Group values that change together into one object.
- Give a default only when it is safe for everybody.
- Validate at the boundary, with a message that says how to fix the input.
- Output what callers need, not whole resources. A whole resource makes every attribute part of your interface.

---
## Own the right lifecycle

```hcl include=modules/kvm-node/variables.tofu block='variable "data_volume_paths"'
```

The module attaches the cache volume but does not own it. Replacing the VM cannot delete the data.

---
## An instantiated tree

```mermaid D11.2 Module instances and addresses (object diagram)
classDiagram
  class root["root : Module"] {
    path = ""
  }
  class b["builder : ModuleInstance"] {
    address = module.node["builder"]
    memory_mib = 8192
  }
  class c["controller : ModuleInstance"] {
    address = module.node["controller"]
    memory_mib = 1024
  }
  class bd["domain : ResourceInstance"] {
    address = module.node["builder"].libvirt_domain.this
  }
  class cd["domain : ResourceInstance"] {
    address = module.node["controller"].libvirt_domain.this
  }
  root *-- b
  root *-- c
  b *-- bd
  c *-- cd
```

---
## When not to write a module

- **Thin wrapper**: it renames the arguments of one resource and adds nothing.
- **Leaky abstraction**: callers must read the module source to use it.
- **Everything switch**: twenty `enable_x` flags describe several modules in one.

A useful module encodes a decision: "this is how we build a VM here".

> **Pitfall.** A `provider` block inside a reusable module. Such a module does not support `count`, `for_each`, or `depends_on`, and you cannot remove it cleanly.

---
## Sources

| Source | Example | Version control |
|---|---|---|
| Local path | `./modules/node` | Same commit |
| Git | `git::https://git.example/node.git?ref=<commit>` | Commit or tag |
| Registry | `acme/node/libvirt` | `version = "~> 2.1"` |
| OCI | `oci://registry.example/modules/node?digest=sha256:...` | Tag or digest |

::: notes
The dependency lock file covers **providers only**. Nothing records the hash of a module. A Git tag or an OCI tag can move, so pin production modules by commit or by digest.
:::

---
<!-- talk -->
## Publish to an OCI registry

```bash include=labs/lab-11/solution/publish.sh
```

The registry that already stores your container images can store modules and providers, with the same access control, replication, and retention.

::: notes
The artifact type and the media type must be exact, or OpenTofu rejects the package. ORAS uses plain HTTP for `localhost` unless you pass `--plain-http=false`, while OpenTofu expects HTTPS. The lab creates a short-lived certificate authority and points `SSL_CERT_FILE` at it, so the system trust store stays untouched.
:::

---
## What is a breaking change?

```mermaid D11.3 Classifying a module change
flowchart LR
  C["Change"] --> Q1{"Existing callers<br/>still valid?"}
  Q1 -- no --> MA["MAJOR"]
  Q1 -- yes --> Q2{"Plan replaces or<br/>destroys anything?"}
  Q2 -- yes --> MA
  Q2 -- no --> Q3{"New input, output,<br/>or resource?"}
  Q3 -- yes --> MI["MINOR"]
  Q3 -- no --> PA["PATCH"]
```

Interfaces are not only variables. A renamed resource without a `moved` block destroys infrastructure in every consumer.

---
## Documentation is part of the interface

- Generate the input and output tables with `terraform-docs`, and fail CI when they are out of date. Check first that your version reads `.tofu` files.
- Keep one small directory per use case in `examples/`.
- Run the examples in `tofu test` through a `module` block, so they cannot rot.
- Write by hand only what a tool cannot know: why the module exists and what it refuses to do.

---
## Ship refactorings with `moved`

```hcl include=labs/lab-11/solution/module-v2/main.tofu
```

---
## Deprecate before you remove

1. Add the new input. Keep the old one with `default = null`.
2. Mark the old one with `deprecated = "Use node.name instead."`
3. Release a minor version. Callers see a warning, not a failure.
4. Remove the old input in the next major version.

The same argument works on outputs. `-deprecation=module:local` limits the warnings to modules from local paths.

---
## EXPERIMENTAL: symbol libraries

A `*.sym.hcl` file shares types, functions, and constants between modules, without any resource.

```text
typedef "node" {
  type = object({ name = string, memory_mib = number })
}

function "fqdn" {
  type = string
  parameter "name" { type = string }
  return = "${param.name}.lab.internal"
}
```

The syntax can change in a patch release. Watch it, and do not publish modules that need it.

---
## Lab 11: publish and upgrade

1. Publish `node` 1.0.0 and 2.0.0 to a local OCI registry over TLS.
2. Confirm that the script refuses to overwrite a published version.
3. Upgrade a consumer. The plan must contain only moves.
4. Pin the consumer by digest.

Verify: `labs/lab-11/verify.sh`

::: notes
### Review questions

1. A module adds a required variable. Major, minor, or patch?
2. When can you delete a `moved` block from a public module?
3. Why is an output that exposes a whole resource expensive to maintain?

### References

- [Module sources](https://opentofu.org/docs/language/modules/sources/)
- [Module packages in OCI registries](https://opentofu.org/docs/cli/oci_registries/module-package/)
- [Symbol libraries](https://opentofu.org/docs/language/symbol-libraries/)
:::
