#!/usr/bin/env bash
# Lab 21: detect drift, then reconcile it by reverting and by codifying.
source "$(dirname "$0")/../platform/lib.sh"
need jq
export TOFU
cp -r "$LAB/solution/." "$WORK/"; cd "$WORK"
quiet "$TOFU" init; quiet "$TOFU" apply -auto-approve

step "no drift right after apply"
quiet ./detect-drift.sh

step "an out-of-band edit is detected with exit code 2"
echo "emergency fix" >motd
expect_exit 2 ./detect-drift.sh; expect_text 'drift detected.*local_file.motd'

step "option 1, revert: apply restores the declared content"
quiet "$TOFU" apply -auto-approve
grep -q OpenTofu motd || die "content not restored"; quiet ./detect-drift.sh

step "option 2, codify: put the emergency fix into configuration"
echo "emergency fix" >motd
quiet "$TOFU" apply -auto-approve -var $'motd=emergency fix\n'
no_change -var $'motd=emergency fix\n'

step "a broken configuration is a failure, not drift"
echo 'resource' >broken.tofu
expect_exit 1 ./detect-drift.sh
