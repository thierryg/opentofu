#!/usr/bin/env bash
# Policy job. No cloud credentials. plan.json contains secrets in plaintext:
# keep it inside the job and delete it, publish only p.tfplan and manifest.json.
set -euo pipefail
out=$(realpath "${1:?output directory}")
conftest test --no-color --policy "${POLICIES:?}" --namespace plan "$out/plan.json"
rm -f "$out/plan.json"
