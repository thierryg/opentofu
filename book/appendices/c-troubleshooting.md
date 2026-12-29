---
id: "C"
title: "Troubleshooting"
---
## Error messages

| Message | Cause | Action |
|---|---|---|
| `Error acquiring the state lock` | Another run, or a dead client | Read the lock details. See Module 10 |
| `Saved plan is stale` | State changed after the plan | Plan and review again |
| `Invalid for_each argument` | Unknown keys | Use keys from configuration, Module 06 |
| `Provider produced inconsistent result after apply` | Provider bug | Report it, pin the previous version |
| `Resource instance managed by newer provider version` | Provider downgraded | Upgrade it again or restore the state |
| `Cycle: ...` | Mutual references | `tofu graph -draw-cycles`, move values to locals |
| `Instance cannot be destroyed` | `prevent_destroy` | Check whether you really want this |
| Checksum mismatch during `init` | Other package or missing platform | Do not delete the lock file. Compare first |
| `Decryption failed` | Wrong key, renamed key provider | Add a fallback, check the metadata names |

## libvirt

| Symptom | Cause |
|---|---|
| `Permission denied` on the backing image | Mode `0600`, or AppArmor with pool and volume disks |
| VM boots with hostname `localhost` | cloud-init did not find the seed disk |
| `Update Not Supported` on a volume | The provider cannot change volumes. Use `-replace` |
| `Inappropriate value for attribute "os"` | `boot_devices` takes objects: `[{ dev = "hd" }]` |

## Collect before you ask for help

```bash
tofu version -json
tofu providers
TF_LOG=debug TF_LOG_PATH=debug.log tofu plan
```

Remove tokens, addresses, and names from `debug.log` before you share it.
