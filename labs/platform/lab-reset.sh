#!/usr/bin/env bash
# Usage: lab-reset.sh NN. Recreates work/lab-NN from its start/ directory.
# Refuses to delete a directory whose state still tracks resources.
set -euo pipefail
[[ ${1:-} =~ ^[0-9]{2}$ ]] || { echo "usage: $0 NN" >&2; exit 2; }
repo=$(cd "$(dirname "$0")/../.." && pwd); lab=$repo/labs/lab-$1 work=$repo/work/lab-$1
[[ -d $lab ]] || { echo "no lab $1" >&2; exit 2; }
while IFS= read -r -d '' state; do
  if grep -q '"mode": "managed"\|"encrypted_data"' "$state" && [[ -z ${FORCE:-} ]]; then
    echo "$state still tracks resources. Run tofu destroy first, or set FORCE=1." >&2; exit 1
  fi
done < <(find "$work" -name terraform.tfstate -print0 2>/dev/null)
rm -rf "$work"; mkdir -p "$work"
[[ -d $lab/start ]] && cp -r "$lab/start/." "$work/"
echo "ready: $work"
