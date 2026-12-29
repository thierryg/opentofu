---
id: "E"
title: "Terraform compatibility"
---
Compared from the changelogs of OpenTofu 1.6 to 1.13 and Terraform 1.12 to 1.17, read on 2026-12-29. "Not found" means that those changelogs do not mention the feature. Both projects move quickly and copy good ideas from each other, so check the release notes of your exact versions.

## Features

| Feature | OpenTofu | Terraform |
|---|---|---|
| Client-side state and plan encryption | 1.7 | Not found |
| `for_each` on `provider` | 1.9 | Not found |
| `-exclude` | 1.9 | Not found |
| Modules and provider mirrors in OCI registries | 1.10 | Not found |
| `lifecycle { enabled }` | 1.11 | Not found |
| Variables in `backend` | 1.8 | Not found |
| Variables in module `source` | 1.8 | 1.15 |
| `lifecycle { destroy = false }` | 1.12 | 1.16 |
| Native S3 locking | 1.10 | 1.10 |
| Ephemeral values | 1.11 | 1.10 |
| Write-only arguments | 1.11 | 1.11 |
| `removed` block | 1.7 | 1.7 |
| `-minimal-refresh` | Not found | 1.17 |
| Actions blocks, `*.tfquery.hcl` | Not found | 1.14 |
| Stacks | Not available | HCP Terraform |

The same name does not guarantee the same syntax or behavior. For example, `removed` and `lifecycle` accept different arguments in each tool.

## Files

| File | OpenTofu | Terraform |
|---|---|---|
| `main.tf` | Read, unless `main.tofu` exists | Read |
| `main.tofu` | Read | Ignored |
| `.terraform.lock.hcl` | Read and written | Read and written, other registry host |
| `*.tftest.hcl` | Read | Read |
| `*.tofutest.hcl` | Read | Ignored |
