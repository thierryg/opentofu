#!/usr/bin/env bash
# Usage: mirror.sh PROVIDER_ZIP REGISTRY/PREFIX/NAMESPACE/TYPE VERSION OS_ARCH
# Pushes one provider package with the layout that oci_mirror expects.
set -euo pipefail
zip=$(realpath "$1") repo=$2 version=$3 platform=${4/_//}
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cp "$zip" "$tmp/"; cd "$tmp"
digest=$(oras push --oci-layout layout:pkg --artifact-type application/vnd.opentofu.provider-target \
  --artifact-platform "$platform" --format go-template='{{.digest}}' "$(basename "$zip"):archive/zip")
oras manifest index create --oci-layout "layout:$version" \
  --artifact-type application/vnd.opentofu.provider "$digest" >/dev/null
oras cp --from-oci-layout "layout:$version" ${ORAS_TO_FLAGS:-} "$repo:$version" >/dev/null
echo "mirrored $repo:$version"
