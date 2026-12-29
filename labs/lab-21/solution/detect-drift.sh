#!/usr/bin/env bash
# Scheduled drift detection. Exit codes: 0 in sync, 2 drift, 1 failure.
# -refresh-only isolates drift from pending configuration changes.
set -uo pipefail
report=${1:-drift.json}
"${TOFU:-tofu}" plan -refresh-only -detailed-exitcode -lock-timeout=60s \
  -input=false -no-color -json-into="$report" >drift.log 2>&1
code=$?
case $code in
  0) echo "in sync" ;;
  2) echo "drift detected"
     jq -r 'select(.type == "resource_drift") | "\(.change.action) \(.change.resource.addr)"' "$report" ;;
  *) echo "detection failed" >&2; cat drift.log >&2; exit 1 ;;
esac
exit "$code"
