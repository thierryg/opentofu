#!/usr/bin/env bash
# Lab 13: OCI provider mirror, offline init, and tamper detection.
source "$(dirname "$0")/../platform/lib.sh"
source "$REPO/labs/platform/tls.sh"
need docker oras zip jq openssl curl
unset TF_PLUGIN_CACHE_DIR
cp -r "$LAB/solution/." "$WORK/"; cd "$WORK"

step "download the package and lock its checksums for two platforms"
quiet "$TOFU" providers mirror -platform=linux_amd64 fs
quiet "$TOFU" providers lock -platform=linux_amd64 -platform=linux_arm64
zip=$(find fs -name '*.zip'); cp .terraform.lock.hcl good.lock

step "push it to the local registry and block every other source"
start_registry registry
quiet ./mirror.sh "$zip" "$registry/tofu/hashicorp/random" 3.9.1 linux_amd64
cat >cli.tfrc <<EOF
provider_installation {
  oci_mirror {
    repository_template = "$registry/tofu/\${namespace}/\${type}"
    include             = ["registry.opentofu.org/*/*"]
  }
}
EOF
export TF_CLI_CONFIG_FILE=$WORK/cli.tfrc
# SSL_CERT_FILE contains only the lab CA, so no public registry can be reached.
quiet "$TOFU" init -lockfile=readonly
quiet "$TOFU" apply -auto-approve

step "a modified package with the same version is rejected"
mkdir evil && cp "$zip" evil/ && (cd evil && echo payload >extra && zip -q "$(basename "$zip")" extra)
quiet ./mirror.sh "evil/$(basename "$zip")" "$registry/tofu/hashicorp/random" 3.9.1 linux_amd64
rm -rf .terraform
expect_exit 1 "$TOFU" init -lockfile=readonly
expect_text "checksum|doesn't match"
cmp -s good.lock .terraform.lock.hcl || die "lock file changed"
