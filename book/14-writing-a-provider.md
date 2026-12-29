---
id: "14"
title: "Writing a provider in Go"
goal: "Build, test, and distribute a provider for an internal API."
part: 3
day: 3
duration: {lecture: 45, lab: 65}
---
## Do you need one?

| Option | Plan shows changes | Detects drift | Effort |
|---|---|---|---|
| `local-exec` with curl | No | No | Low |
| `external` data source | No | Read only | Low |
| Generic REST provider | Partly | Partly | Low |
| **Custom provider** | Yes | Yes | Days |

Write a provider when the object has a life of its own: it is created, changed, drifts, and must be released. A board reservation is a good example.

---
## Building blocks

```mermaid D14.1 Provider framework types in the hil provider
classDiagram
  direction LR
  class hilProvider {
    +Metadata()
    +Schema()
    +Configure()
    +Resources()
    +DataSources()
  }
  class reservationResource {
    +Schema()
    +Create()
    +Read()
    +Update()
    +Delete()
    +ImportState()
  }
  class boardsDataSource {
    +Schema()
    +Read()
  }
  class client {
    -endpoint
    -token
    +do(ctx, method, path)
    +waitActive(ctx, id)
  }
  class reservationModel {
    +ID
    +Board
    +Owner
    +Purpose
    +ConsoleURL
  }
  hilProvider --> reservationResource : creates
  hilProvider --> boardsDataSource : creates
  hilProvider --> client : configures
  reservationResource --> client : calls
  boardsDataSource --> client : calls
  reservationResource ..> reservationModel : reads and writes
```

---
## Package layout

```mermaid D14.4 Components of the provider repository
flowchart LR
  M["main.go<br/>serves protocol 6"] --> P["internal/provider<br/>provider.go"]
  P --> R["reservation_resource.go"]
  P --> D["boards_data_source.go"]
  R --> C["client.go<br/>HTTP, polling"]
  D --> C
  T["provider_test.go"] --> P
  T --> C
  DF["Dockerfile<br/>test, testacc, dist"] --> M
  C --> API["HIL controller API"]
```

---
## Schema: describe behavior, not only types

| Flag | Meaning |
|---|---|
| `Required` | The user sets it |
| `Optional` | The user may set it |
| `Computed` | The provider sets it, unknown in the plan |
| `Optional` + `Computed` | Default from the provider |
| `Sensitive` | Masked in output, stored in state |
| `WriteOnly` | Sent, never stored |

Two plan modifiers do most of the work:

- `RequiresReplace()`: this change cannot happen in place.
- `UseStateForUnknown()`: this computed value never changes after creation, so keep it in the plan.

::: notes
Without `UseStateForUnknown()` on `id`, changing `owner` would show `id = (known after apply)`, and every resource that refers to the ID would look like it might change too. One missing modifier makes the plans of all consumers noisy.
:::

---
<!-- talk -->
## Create with polling

```mermaid D14.2 Asynchronous creation
sequenceDiagram
  autonumber
  participant T as tofu core
  participant P as hil provider
  participant A as HIL API
  T->>P: ApplyResourceChange (create)
  P->>A: POST /v1/reservations
  A-->>P: 202, id, status pending
  P->>P: Save the ID in state now
  loop Until active or timeout
    P->>A: GET /v1/reservations/id
    A-->>P: status
  end
  P-->>T: Final state
  Note over P,T: On timeout: return the error and the state.<br/>The resource is tainted, not orphaned.
```

---
## Save the ID before you wait

```go
	var out reservation
	if err := r.client.do(ctx, http.MethodPost, "/v1/reservations", in, &out); err != nil {
		resp.Diagnostics.AddError("Cannot reserve board", err.Error())
		return
	}
	m.fill(out)
	resp.Diagnostics.Append(resp.State.Set(ctx, &m)...) // before polling

	wait, cancel := context.WithTimeout(ctx, createTimeout)
	defer cancel()
	out, err := r.client.waitActive(wait, out.ID)
```

::: notes
If the provider waits first and fails, OpenTofu never learns that the reservation exists. The board stays blocked, and nobody knows which run did it.
:::

---
## Read decides what drift means

```go
	out, err := r.client.get(ctx, m.ID.ValueString())
	if errors.Is(err, errNotFound) {
		resp.State.RemoveResource(ctx) // gone: plan a create
		return
	}
	if err != nil {
		resp.Diagnostics.AddError("Cannot read reservation", err.Error())
		return
	}
```

> A network error is **not** "not found". A provider that confuses them plans to recreate everything during an outage.

---
## The board's own state machine

```mermaid D14.3 HIL board reservation
stateDiagram-v2
  direction LR
  [*] --> Free
  Free --> Pending: POST, 202
  Pending --> Active: board powered and flashed
  Pending --> Failed: power or console fault
  Active --> Active: PATCH owner
  Active --> Free: DELETE
  Failed --> Free: DELETE
  Active --> Free: released out of band
```

Map each state to a provider answer before you write code.

---
## Robustness and secrecy

- Set a timeout on every request, and honor `ctx`. Ctrl-C must stop the polling.
- Limit the response size. Escape IDs in URLs.
- Retry only idempotent calls, with backoff.
- Never log the token. Mark it `Sensitive`, and prefer an environment variable.
- Warn when the endpoint is still unknown during the plan.

> **Pitfall.** Returning a value that differs from the plan: `Provider produced inconsistent result after apply`. The usual cause is an API that normalizes strings, for example to lowercase.

---
## Beyond resources

| Need | Framework feature |
|---|---|
| Reject bad input before the API sees it | Validators on attributes |
| Issue a short-lived console token | Ephemeral resource |
| Parse a board name in expressions | Provider-defined function |
| Change the schema after a release | `Version` and `UpgradeState` |
| Trace without leaks | `tflog` with masked fields |

Never change the type of an attribute without a state upgrader. Existing states stop loading, and users cannot fix that from their configuration.

::: notes
The lab provider implements a resource, a data source, and import. The other features are good extensions of Lab 14: start with a validator on `board`, then add an ephemeral `hil_console_token`.
:::

---
## Test at three levels

| Level | Tool | Speed |
|---|---|---|
| Client logic | `httptest` | Milliseconds |
| Provider with a real `tofu` | `terraform-plugin-testing` | Seconds |
| Against the real controller | Nightly pipeline | Minutes |

```bash
make -C provider-hil test      # gofmt, go vet, unit tests
make -C provider-hil testacc   # create, update, import, replace, destroy
```

::: notes
The acceptance test runs the OpenTofu binary, not Terraform. Three variables select it: `TF_ACC=1`, `TF_ACC_TERRAFORM_PATH` for the binary, and `TF_ACC_PROVIDER_HOST=registry.opentofu.org`.

The test also checks that the fake lab is empty at the end. A leaked reservation fails the test.
:::

---
## Distribute

1. Build for each platform with `CGO_ENABLED=0` and `-trimpath`.
2. Create ZIP files named `terraform-provider-hil_0.1.0_linux_amd64.zip`.
3. Sign the `SHA256SUMS` file.
4. Publish to a registry, or push to your OCI mirror (Module 13).

For one team, a `filesystem_mirror` with the output of `make provider` is enough.

---
## Lab 14: lease a board

1. Build the provider and start the mock controller.
2. Reserve the first ARM64 board and check that the apply waits.
3. Change the owner. The plan must show an update, not a replacement.
4. Import the reservation, then release it behind OpenTofu's back.

```hcl include=labs/lab-14/solution/main.tofu block='resource "hil_board_reservation" "target"'
```

Verify: `labs/lab-14/verify.sh`

::: notes
### Review questions

1. The API returns 403 on read because a token expired. What must `Read` do?
2. Which attributes need `UseStateForUnknown()`, and which must not have it?
3. How would you add a "force release" action without breaking the declarative model?

### References

- [Plugin framework](https://developer.hashicorp.com/terraform/plugin/framework)
- Source of the lab provider: `provider-hil/`
:::
