#!/usr/bin/env bash
# Run verify scripts in parallel: run-all.sh [lab-03 capstone ...]
# JOBS limits concurrency. VM labs take 0.5 to 1.5 GiB of memory each.
set -uo pipefail
cd "$(dirname "$0")/.."
(($#)) || set -- lab-?? capstone
logs=$(mktemp -d); trap 'rm -rf "$logs"' EXIT; export logs
labs=(); for l in "$@"; do [[ -x $l/verify.sh ]] && labs+=("$l"); done
printf '%s\n' "${labs[@]}" | xargs -P "${JOBS:-6}" -I{} sh -c './{}/verify.sh >"$logs/{}" 2>&1'
failed=0
for l in "${labs[@]}"; do tail -1 "$logs/$l"; tail -1 "$logs/$l" | grep -q ^PASS || { cat "$logs/$l"; failed=1; }; done
exit "$failed"
