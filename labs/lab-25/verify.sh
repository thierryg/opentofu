#!/usr/bin/env bash
# Lab 25: Terraform -> OpenTofu -> rollback -> OpenTofu -> encryption.
# Set TERRAFORM to a Terraform binary. 1.5.7 is the last MPL 2.0 release.
source "$(dirname "$0")/../platform/lib.sh"
TERRAFORM=${TERRAFORM:-terraform}; need "$TERRAFORM"
cp -r "$LAB/start/." "$WORK/"; cd "$WORK"
unset TF_PLUGIN_CACHE_DIR

step "baseline deployed by Terraform"
quiet "$TERRAFORM" init; quiet "$TERRAFORM" apply -auto-approve
host=$("$TERRAFORM" output -raw host)
cp terraform.tfstate backup.tfstate; cp .terraform.lock.hcl terraform.lock.backup

step "OpenTofu plans no change on the same state"
quiet "$TOFU" init; no_change
grep -q registry.opentofu.org .terraform.lock.hcl || die "lock file not extended"
quiet "$TOFU" apply -auto-approve

step "rollback: Terraform still reads the state"
cp terraform.lock.backup .terraform.lock.hcl
quiet "$TERRAFORM" init; expect_exit 0 "$TERRAFORM" plan -detailed-exitcode

step "second cutover, then encryption"
quiet "$TOFU" init
cp "$LAB/solution/encryption.tofu" .
export TF_VAR_state_passphrase=lab-only-long-passphrase
quiet "$TOFU" init -reconfigure
"$TOFU" state pull | sed "s/\"serial\": \([0-9]*\)/\"serial\": 9\1/" >bump.json; quiet "$TOFU" state push bump.json
[[ $("$TOFU" output -raw host) == "$host" ]] || die "identity changed"

step "Terraform can no longer read it: the rollback window is closed"
expect_exit 1 "$TERRAFORM" plan
