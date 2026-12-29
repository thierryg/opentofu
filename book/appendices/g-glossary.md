---
id: "G"
title: "Glossary"
---
| Term | Meaning |
|---|---|
| Address | Unique path of an object, such as `module.node["a"].libvirt_domain.this` |
| AES-GCM | Authenticated symmetric encryption. Detects modification |
| Backend | Where state is stored and locked |
| cty | Type system library behind HCL values |
| DAG | Directed acyclic graph |
| Data source | Read-only query to a provider |
| Drift | Difference between recorded and actual state |
| Early evaluation | Use of variables before the plan, during `init` |
| Ephemeral value | Value that is never written to state or plan |
| Envelope encryption | Data key encrypts data, master key encrypts the data key |
| Forget | Remove from state without destroying |
| HCL | HashiCorp Configuration Language, version 2 |
| HIL | Hardware in the loop: tests that run on real boards |
| IaC | Infrastructure as Code |
| Idempotence | Running twice has the same effect as running once |
| KMS | Key management service |
| Lineage | Identifier that a state keeps for its whole life |
| Lock file | `.terraform.lock.hcl`, provider versions and hashes |
| Meta-argument | Argument that the core handles, such as `count` or `lifecycle` |
| OCI | Open Container Initiative, registry and image formats |
| OIDC | OpenID Connect, used for workload identity |
| OPA, Rego | Policy engine and its language |
| OpenBao | Open source fork of Vault, hosted by the Linux Foundation |
| PBKDF2 | Function that derives a key from a passphrase |
| Provider | Plugin that translates resources into API calls |
| Root module | Directory where `tofu` runs |
| Saved plan | File with exact actions, tied to one state serial |
| Serial | Counter that grows with each state write |
| SLSA | Supply-chain Levels for Software Artifacts |
| sstate | Yocto shared state cache |
| SSDF | NIST Secure Software Development Framework |
| Tainted | Marked for replacement on the next apply |
| Transit | OpenBao engine that encrypts without storing data |
| Workspace | Named state under one configuration |

## Further reading

- Yevgeniy Brikman, *Terraform: Up & Running*, 3rd edition, O'Reilly. Most of it applies to OpenTofu.
- Kief Morris, *Infrastructure as Code*, 3rd edition, O'Reilly
- [OpenTofu documentation](https://opentofu.org/docs/)
- [OpenTofu blog](https://opentofu.org/blog/)
