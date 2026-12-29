#!/usr/bin/env bash
# Plan job. Read-only credentials. Produces an encrypted plan and a manifest
# that binds the plan to one commit.
# TF_ENCRYPTION must define an enforced plan encryption method.
set -euo pipefail
: "${COMMIT:?}" "${TF_ENCRYPTION:?plan encryption is mandatory}"
out=$(realpath "${1:?output directory}"); tofu=${TOFU:-tofu}
cd "$(dirname "$0")/../infra"
"$tofu" init -input=false -lockfile=readonly
"$tofu" plan -input=false -lock-timeout=60s -out="$out/p.tfplan"
"$tofu" show -json "$out/p.tfplan" >"$out/plan.json"
(cd "$out" && jq -n --arg commit "$COMMIT" --arg sha256 "$(sha256sum p.tfplan | cut -d' ' -f1)" \
  --argjson created "$(date +%s)" '{commit: $commit, sha256: $sha256, created: $created}' >manifest.json)
