#!/usr/bin/env bash
# Usage: publish.sh MODULE_DIR REGISTRY/REPOSITORY VERSION
# Packages a module as an OCI artifact that OpenTofu accepts.
set -euo pipefail
dir=$1 repo=$2 version=$3
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
(cd "$dir" && zip -qrX "$tmp/module.zip" . -x '.terraform/*' '*.tfstate*')
if oras manifest fetch ${ORAS_FLAGS:-} "$repo:$version" >/dev/null 2>&1; then
  echo "refusing to overwrite $repo:$version" >&2; exit 1
fi
cd "$tmp"
oras push ${ORAS_FLAGS:-} --artifact-type=application/vnd.opentofu.modulepkg \
  "$repo:$version" module.zip:archive/zip
