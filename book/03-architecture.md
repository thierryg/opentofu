---
id: "03"
title: "Architecture and plugin protocol"
goal: "Follow a request from the command line to a target API."
part: 1
day: 1
duration: {lecture: 45, lab: 15}
---
<!-- talk -->
## Component view

```mermaid D03.1 OpenTofu core, provider processes, and external systems
flowchart LR
  subgraph CFG["Configuration"]
    F["*.tofu, *.tf"]
    V["Variables<br/>tfvars, environment"]
    L[".terraform.lock.hcl"]
  end
  subgraph CORE["OpenTofu core process"]
    C["Config loader<br/>early evaluation"] --> G["Graph builder<br/>and walker"]
    G <--> E["Expression evaluator<br/>cty values"]
    G <--> S["State manager"]
    S <--> X["Encryption layer"]
  end
  subgraph PROV["Provider processes"]
    P1["libvirt provider"]
    P2["custom HIL provider"]
  end
  F --> C
  V --> C
  L --> C
  G <-- "gRPC, local socket" --> P1
  G <-- "gRPC, local socket" --> P2
  X <--> B[("State backend")]
  X <--> K["Key provider<br/>OpenBao or KMS"]
  P1 --> T1["libvirtd"]
  P2 --> T2["HIL controller API"]
```

::: notes
The core knows nothing about virtual machines or boards. It knows configuration, graphs, values, and state. Every domain-specific behavior lives in a provider, which is a separate executable.
:::

---
## Who does what

| Core | Provider |
|---|---|
| Parse and merge configuration | Publish a schema for each resource type |
| Build and walk the graph | Validate attribute values |
| Evaluate expressions | Predict the planned state of one object |
| Compare, plan, order | Call the target API |
| Store and encrypt state | Report the resulting attributes |

---
## Provider startup

```mermaid D03.2 Plugin handshake
sequenceDiagram
  autonumber
  participant C as tofu core
  participant O as Operating system
  participant P as Provider process
  C->>C: Check package hash against the lock file
  C->>O: Start provider with a magic cookie and a client certificate
  O->>P: exec
  P->>P: Create a Unix socket and a server certificate
  P-->>C: stdout: protocol versions, socket path, certificate
  C->>P: Connect with mutual TLS over the socket
  C->>P: GetProviderSchema
  P-->>C: Provider, resource, and function schemas
  C->>P: ConfigureProvider (endpoint, credentials)
  P-->>C: Diagnostics
```

::: notes
The cookie is not a security feature. It only stops users from running the plugin by hand. The certificates are generated for each run, so another local user cannot join the conversation even if they can see the socket.
:::

---
## The provider service

```mermaid D03.3 Main operations of the provider interface, protocol version 6
classDiagram
  class ProviderService {
    <<interface>>
    +GetProviderSchema()
    +ValidateProviderConfig()
    +ConfigureProvider()
    +StopProvider()
  }
  class ManagedResource {
    <<interface>>
    +ValidateResourceConfig()
    +UpgradeResourceState()
    +ReadResource()
    +PlanResourceChange()
    +ApplyResourceChange()
    +ImportResourceState()
    +MoveResourceState()
  }
  class DataSource {
    <<interface>>
    +ReadDataSource()
  }
  class EphemeralResource {
    <<interface>>
    +OpenEphemeralResource()
    +RenewEphemeralResource()
    +CloseEphemeralResource()
  }
  class ProviderFunction {
    <<interface>>
    +CallFunction()
  }
  ProviderService *-- ManagedResource
  ProviderService *-- DataSource
  ProviderService *-- EphemeralResource
  ProviderService *-- ProviderFunction
```

---
## The protocol in detail

- gRPC over a Unix socket, with protocol versions 5 and 6
- Values travel as MessagePack-encoded cty values, so unknown values survive
- Create, update, and delete share one call: `ApplyResourceChange`
- The provider returns opaque **private data**, stored in state next to the attributes

::: notes
There is no separate create call. A null prior state means create, and a null planned state means delete. Provider frameworks split this call into the familiar create, update, and delete functions.
:::

---
<!-- talk -->
## The contract that makes a plan trustworthy

1. In the plan, the provider returns every value it can predict and marks the rest unknown.
2. In the apply, each value that was known in the plan must come back **unchanged**.

If the provider breaks rule 2, the core reports `Provider produced inconsistent result after apply`.

::: notes
The contract covers what the provider declares. It does not promise that the API call succeeds. The libvirt provider gives a real example: version 0.9.9 plans an in-place update of a storage volume, then fails with "Update Not Supported" during apply. The plan was well formed, and the operation was still impossible.
:::

---
## Processes and sockets on a Linux host

```mermaid D03.4 Deployment view of a running plan
flowchart TB
  subgraph HOST["Linux host, one operator account"]
    direction TB
    T["tofu<br/>PID 4100"]
    P1["terraform-provider-libvirt<br/>PID 4112"]
    P2["terraform-provider-hil<br/>PID 4113"]
    SK[["/tmp/plugin*.sock"]]
    ENV["Environment<br/>HIL_TOKEN, BAO_TOKEN"]
    T -- "fork, exec" --> P1
    T -- "fork, exec" --> P2
    P1 --- SK
    P2 --- SK
    T --- SK
    ENV -. "inherited" .-> P1
    ENV -. "inherited" .-> P2
  end
  P1 --> LV["/run/libvirt/libvirt-sock"]
  P2 --> API["https://hil.lab.internal"]
```

---
<!-- talk -->
## The privilege consequence

- A provider is native code that runs with **your** permissions.
- It inherits your environment, including every token in it.
- It runs during `plan`, before anyone approves anything.

> **Pitfall.** Treating providers as configuration. They are third-party executables. Pin, verify, and mirror them as you would any other binary.

---
## Lab 03: observe the machinery

1. Run a plan under `strace -f` and find the provider's `execve` and `bind` calls.
2. Set `TF_LOG=trace` and find the three RPCs of a create plan, in order.
3. Match the process IDs in both outputs.

```bash
strace -f -qq -e trace=execve,bind,connect -o strace.log tofu plan
TF_LOG=trace TF_LOG_PATH=trace.log tofu plan
grep -oE 'GetProviderSchema|ConfigureProvider|PlanResourceChange' trace.log | uniq
```

Verify: `labs/lab-03/verify.sh`

::: notes
### Review questions

1. Why does the core start the provider again for `apply` instead of keeping it from `plan`?
2. Which RPC does a refresh use?
3. A provider needs an API token. Compare the exposure of a provider argument and of an environment variable.

### References

- [Provider plugin internals](https://opentofu.org/docs/plugin/)
- [Debugging](https://opentofu.org/docs/internals/debugging/)
:::
