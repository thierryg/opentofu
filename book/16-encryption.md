---
id: "16"
title: "State and plan encryption"
goal: "Deploy client-side encryption and rotate keys without losing state."
part: 4
day: 4
duration: {lecture: 35, lab: 50}
---
<!-- talk -->
## Encryption at rest is not enough

| Threat | Bucket encryption | Client-side encryption |
|---|---|---|
| Stolen disk | Covered | Covered |
| Over-broad read permission on the bucket | **Not covered** | Covered |
| Curious storage administrator | **Not covered** | Covered |
| State copied to a laptop or an artifact | **Not covered** | Covered |
| Compromised operator who runs `tofu` | Not covered | Not covered |
| Replay of an older state | Not covered | **Not covered** |

OpenTofu encrypts before the data leaves the process. The backend never sees plaintext.

---
## Key providers and methods

```mermaid D16.1 Encryption configuration model
classDiagram
  class KeyProvider {
    <<interface>>
    +provide(metadata) key
  }
  class pbkdf2 {
    +passphrase
    +iterations = 600000
  }
  class openbao {
    +key_name
    +key_length
  }
  class aws_kms
  class gcp_kms
  class azure_vault
  class external {
    +command
  }
  class Method {
    <<interface>>
    +encrypt()
    +decrypt()
  }
  class aes_gcm {
    +keys
  }
  class unencrypted
  class Target {
    +method
    +fallback
    +enforced
  }
  KeyProvider <|.. pbkdf2
  KeyProvider <|.. openbao
  KeyProvider <|.. aws_kms
  KeyProvider <|.. gcp_kms
  KeyProvider <|.. azure_vault
  KeyProvider <|.. external
  Method <|.. aes_gcm
  Method <|.. unencrypted
  aes_gcm --> KeyProvider : keys
  Target --> Method : state, plan
```

---
<!-- talk -->
## A complete configuration

```hcl include=labs/lab-16/solution/2-enforce.tofu.txt block='terraform'
```

`enforced = true` refuses to read or write plaintext, even if someone removes the method later.

---
## Envelope encryption

```mermaid D16.2 One data key per write, wrapped by OpenBao Transit
sequenceDiagram
  autonumber
  participant T as tofu
  participant K as OpenBao Transit
  participant B as Backend
  T->>B: Read state envelope
  B-->>T: Ciphertext and wrapped key
  T->>K: Decrypt wrapped key
  K-->>T: Data key 1
  T->>T: AES-GCM decrypt, plan, apply
  T->>K: Generate data key
  K-->>T: Data key 2, plaintext and wrapped
  T->>T: AES-GCM encrypt
  T->>B: Ciphertext, wrapped key 2, serial, lineage
```

The master key never leaves OpenBao. OpenBao logs every use of it.

---
## What stays readable

```text
{
  "serial": 43,
  "lineage": "7b0f2c1e-...",
  "meta": { "key_provider.openbao.transit": "<wrapped data key>" },
  "encrypted_data": "...",
  "encryption_version": "v0"
}
```

- Backends need serial and lineage for their safety checks.
- `meta` holds the salt or the wrapped key, never the key.
- Metadata is tied to the **name** of the key provider. Do not rename it. Use a fallback, or set `encrypted_metadata_alias`.

---
<!-- talk -->
## Migration and rollover

```mermaid D16.3 From plaintext to enforced, then to a new key
stateDiagram-v2
  Plaintext --> Encrypted: method aes_gcm, fallback unencrypted, one state write
  Encrypted --> Enforced: remove fallback, enforced = true
  Enforced --> RollingOver: new method, fallback to the old one
  RollingOver --> Enforced: one state write, remove fallback
```

OpenTofu **reads** with the method first, then with the fallback. It always **writes** with the method.

---
## The step that people miss

> A plan or apply **without changes may not rewrite the state**. If you remove the fallback too early, OpenTofu cannot read the old data.

Force one write and check the result before you remove the fallback:

```bash
tofu state pull | jq '.serial += 1' > bump.json
tofu state push bump.json && shred -u bump.json
jq -r '.meta | keys[]' terraform.tfstate     # must name the new provider
```

::: notes
`state pull` prints the **decrypted** state. Treat `bump.json` as a secret and delete it. On a remote backend, check the stored object, not a local copy.
:::

---
## Read an encrypted remote state

```hcl
terraform {
  encryption {
    key_provider "openbao" "network" {
      key_name = "tofu-state-network"
    }
    method "aes_gcm" "network" {
      keys = key_provider.openbao.network
    }
    remote_state_data_sources {
      remote_state_data_source "network" {
        method = method.aes_gcm.network
      }
    }
  }
}
```

The reader needs permission to decrypt the **complete** state of the other stack. A published contract (Module 10) avoids that.

---
## Rotation

- **Transit or KMS key rotation**: old versions stay valid for decryption. New writes use the new version. No configuration change.
- **Passphrase change**: needs a rollover with a fallback.
- Use one master key per state. A leaked permission then exposes one state.

::: notes
Rotation does not re-encrypt old copies. Versions in the bucket stay wrapped with the old key version. If a key is compromised, rotate the **secrets inside the state** too, because the attacker may already hold a copy.
:::

---
## Configure from the environment

```bash
export TF_ENCRYPTION='
key_provider "openbao" "transit" { key_name = "tofu-state" }
method "aes_gcm" "transit" { keys = key_provider.openbao.transit }
state { method = method.aes_gcm.transit }
plan  { method = method.aes_gcm.transit }'
```

The environment overrides the code. Keep `enforced = true` in the code, so a missing variable stops the run instead of writing plaintext.

---
<!-- talk -->
## Residual risks

- **Replay**: an old encrypted state decrypts without any warning. Lab 16 shows it.
- **Key loss**: no key, no state. There is no recovery path.
- **Loss of the file**: encryption is not a backup.
- **Memory and logs**: providers and `TF_LOG` still see plaintext.

> **Pitfall.** Enabling enforcement before you have tested key recovery. Restore the key from backup into an empty OpenBao first, and read a state with it.

---
## Lab 16: encrypt, roll over, attack

1. Encrypt an existing plaintext state with a passphrase, then enforce.
2. Roll over to OpenBao Transit and rotate the key.
3. Replace the state with an older encrypted copy. Observe that nothing complains.
4. Delete the key and read the error.

Verify: `labs/lab-16/verify.sh`

::: notes
### Review questions

1. Your bucket already uses a customer-managed KMS key. What does client-side encryption add?
2. Design a control that detects a replayed state.
3. Why does the plan file need encryption even when it lives for ten minutes?

### References

- [State and plan encryption](https://opentofu.org/docs/language/state/encryption/)
- [OpenBao Transit](https://openbao.org/docs/secrets/transit/)
:::
