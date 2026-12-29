#!/usr/bin/env bash
# Apply job. Write credentials, protected environment.
# APPROVED_SHA256 comes from the approval, not from the artifact store.
set -euo pipefail
: "${COMMIT:?}" "${APPROVED_SHA256:?}"
out=$(realpath "${1:?artifact directory}"); tofu=${TOFU:-tofu}; max_age=${MAX_AGE:-3600}
fail() { echo "refused: $*" >&2; exit 3; }
actual=$(sha256sum "$out/p.tfplan" | cut -d' ' -f1)
[[ $actual == "$APPROVED_SHA256" ]] || fail "plan digest differs from the approved one"
[[ $(jq -r .commit "$out/manifest.json") == "$COMMIT" ]] || fail "plan was made for another commit"
(($(date +%s) - $(jq -r .created "$out/manifest.json") <= max_age)) || fail "plan expired"
cd "$(dirname "$0")/../infra"
"$tofu" init -input=false -lockfile=readonly
"$tofu" apply -input=false "$out/p.tfplan"   # The saved plan. Never plan again here.
