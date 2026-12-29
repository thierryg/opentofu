---
id: "21"
title: "Drift, observability, and recovery"
goal: "Detect divergence early and recover under pressure."
part: 5
day: 5
duration: {lecture: 25, lab: 30}
---
## Where drift comes from

- Someone fixes an incident in the console
- Another tool manages the same attribute
- The platform changes a default or rotates a value
- A controller, such as an autoscaler, does its job

Drift is a symptom. The useful question is why the change did not go through the pipeline.

---
## Scheduled detection

```mermaid D21.2 Detection and alert
sequenceDiagram
  autonumber
  participant S as Scheduler
  participant J as Drift job, read role
  participant A as Target API
  participant M as Alerting
  participant O as Stack owner
  S->>J: Every night, one job per state
  J->>A: plan -refresh-only -detailed-exitcode
  A-->>J: Actual state
  alt Exit 0
    J->>M: Heartbeat
  else Exit 2
    J->>M: Drift, with addresses
    M->>O: Ticket
  else Exit 1
    J->>M: Detection failed
    M->>O: Alert, monitoring is blind
  end
```

A failing detector is worse than drift: nobody notices it. Alert on a missing heartbeat.

---
## The detector

```bash include=labs/lab-21/solution/detect-drift.sh
```

`-refresh-only` reports drift alone. A normal plan mixes drift with changes that are waiting to be applied.

---
## Triage

```mermaid D21.1 Revert, accept, or codify
flowchart LR
  D["Drift reported"] --> Q1{"Security<br/>relevant?"}
  Q1 -- yes --> I["Open an incident first<br/>keep the evidence"]
  Q1 -- no --> Q2{"Change<br/>wanted?"}
  Q2 -- no --> R["Revert<br/>normal apply"]
  Q2 -- yes --> Q3{"Who owns the<br/>attribute?"}
  Q3 -- "OpenTofu" --> C["Codify<br/>change the code, plan is empty"]
  Q3 -- "another system" --> G["ignore_changes"]
```

> **Pitfall.** Automatic remediation. At 3 a.m., it reverts the emergency fix that keeps production alive.

---
## Observability

- **Traces** (EXPERIMENTAL): OpenTelemetry spans for init, plan, and provider calls

```bash
export OTEL_TRACES_EXPORTER=otlp
export OTEL_EXPORTER_OTLP_ENDPOINT=http://localhost:4318
export OTEL_EXPORTER_OTLP_INSECURE=true
tofu plan
```

- **Events**: `-json-into=events.json`
- **Indicators**: plan duration, resources per state, share of failed applies, age of the oldest drift

::: notes
Tracing is off by default, and data goes only to the endpoint that you configure. Since 1.13, `local-exec` passes the `TRACEPARENT` variable to child processes, so a script can continue the trace.
:::

---
## Debugging

| Question | Tool |
|---|---|
| What does the core do? | `TF_LOG_CORE=debug` |
| What does the provider send? | `TF_LOG_PROVIDER=trace` |
| Why is this value odd? | `tofu console` |
| Why this order? | `tofu graph -draw-cycles` |
| What does the schema allow? | `tofu providers schema -json` |

> Trace logs contain request bodies and tokens. Do not attach them to a public issue.

---
<!-- talk -->
## Incident runbook

```mermaid D21.3 First decisions in a state incident
flowchart LR
  A["Freeze pipeline,<br/>copy state, plan,<br/>and logs"] --> D{"State<br/>readable?"}
  D -- "no" --> E["Restore the key<br/>or a state version"]
  D -- "yes" --> G["Plan, compare with<br/>the failed log"]
  E --> G
  G --> H{"Orphans?"}
  H -- "yes" --> I["Import them"]
  H -- "no" --> J["Empty plan,<br/>unfreeze"]
  I --> J
```

Freeze first. Most damage comes from the second apply, not from the first.

---
## Practice the four failures

| Drill | Success means |
|---|---|
| Lost state | Rebuilt or restored, empty plan |
| Lost key | Restored from backup, state readable |
| Object deleted by hand | One create, nothing else |
| Failed provider upgrade | Back on the previous version and state |

**Break-glass access**: a sealed, monitored account for emergencies. Using it must trigger an alert and a follow-up that brings the change back into code.

---
## Lab 21: two ways to reconcile

1. Change the managed file by hand.
2. Detect the change with exit code 2.
3. Revert it with an apply.
4. Change it again and codify the change. The plan must be empty.

Verify: `labs/lab-21/verify.sh`

::: notes
The verification uses a local file, so it runs everywhere. As an extension, change the memory of a VM from Lab 23 with `virsh setmaxmem` and repeat.

### Review questions

1. Why does the detector use a read-only role, and what can it still not see?
2. A stack drifts every night in the same attribute. What do you suspect?
3. How long can you run without your OpenTofu pipeline? Who decides what happens then?

### References

- [OpenTelemetry tracing](https://opentofu.org/docs/internals/tracing/)
- [Debugging](https://opentofu.org/docs/internals/debugging/)
:::
