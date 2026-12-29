#!/usr/bin/env bash
# Checks syntax and schemas. Creates nothing and needs no credentials.
# Downloads about 1 GB of providers into a temporary directory.
set -euo pipefail
cd "$(dirname "$0")"
tofu=${TOFU:-tofu}
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
check() {
  mkdir "$work/$1" && cp "$1"/*.tofu "$work/$1/" && cd "$work/$1"
  "$tofu" init -input=false -no-color >log 2>&1 &&
    "$tofu" validate -no-color >>log 2>&1 && echo "  ok: $1" && rm -rf .terraform && return
  echo "FAIL: $1"; tail -25 log; return 1
}
pids=()
for d in */; do check "${d%/}" & pids+=($!); done
rc=0
for p in "${pids[@]}"; do wait "$p" || rc=1; done
exit "$rc"
