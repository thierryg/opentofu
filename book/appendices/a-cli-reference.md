---
id: "A"
title: "CLI reference"
---
## Workflow

| Command | Purpose |
|---|---|
| `tofu init [-upgrade] [-lockfile=readonly] [-backend=false]` | Prepare the directory |
| `tofu fmt -recursive [-check] [-diff]` | Format |
| `tofu validate [-json] [-lint=all]` | Check without the API |
| `tofu plan -out=FILE [-detailed-exitcode]` | Predict and save |
| `tofu apply FILE` | Execute a saved plan |
| `tofu destroy [-suppress-forget-errors]` | Remove everything |
| `tofu show [-json] [FILE]` | Read a state or a plan |
| `tofu output [-json] [-raw NAME]` | Read outputs |
| `tofu console` | Evaluate expressions |
| `tofu test [-filter=FILE] [-verbose]` | Run tests |

## State and refactoring

| Command | Purpose |
|---|---|
| `tofu state list`, `state show ADDR` | Inspect |
| `tofu state pull`, `state push FILE` | Raw access, decrypted |
| `tofu state mv`, `state rm` | Prefer `moved` and `removed` blocks |
| `tofu state replace-provider OLD NEW` | Change a provider address |
| `tofu import ADDR ID` | Prefer an `import` block |
| `tofu force-unlock ID` | Remove a stale lock |
| `tofu workspace list`, `new`, `select`, `delete` | Workspaces |

## Providers and diagnostics

| Command | Purpose |
|---|---|
| `tofu providers lock -platform=OS_ARCH` | Complete the lock file |
| `tofu providers mirror DIR` | Download packages |
| `tofu providers schema -json` | Export schemas |
| `tofu graph [-type=plan] [-plan=FILE]` | Dependency graph |
| `tofu version -json` | Versions for scripts |

## Environment variables

| Variable | Effect |
|---|---|
| `TF_VAR_name` | Value of an input variable |
| `TF_ENCRYPTION` | Encryption configuration, merged over the code |
| `TF_CLI_CONFIG_FILE` | CLI configuration path |
| `TF_CLI_ARGS`, `TF_CLI_ARGS_plan` | Extra arguments |
| `TF_PLUGIN_CACHE_DIR` | Shared provider cache |
| `TF_DATA_DIR` | Replaces `.terraform` |
| `TF_WORKSPACE` | Selects a workspace |
| `TF_IN_AUTOMATION`, `TF_INPUT=0` | Non-interactive use |
| `TF_LOG`, `TF_LOG_CORE`, `TF_LOG_PROVIDER`, `TF_LOG_PATH` | Logging |
| `TF_STATE_PERSIST_INTERVAL` | Seconds between state snapshots, minimum 20 |
