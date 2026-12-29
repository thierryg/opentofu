#!/usr/bin/env bash
# Lab 15: mocked contract tests, per-instance overrides, and a failing mutation.
source "$(dirname "$0")/../platform/lib.sh"
cp -r "$REPO/modules/kvm-node" "$WORK/kvm-node"; cp -r "$LAB/solution" "$WORK/solution"

step "the kvm-node contract tests pass without a hypervisor"
cd "$WORK/kvm-node"; quiet "$TOFU" init; quiet "$TOFU" test; expect_text '5 passed, 0 failed'

step "mutation check: weakening the validation makes the tests fail"
sed -i 's/>= 512/>= 1/' variables.tofu
expect_exit 1 "$TOFU" test; expect_text 'rejects_small_memory'

step "per-instance override"
cd "$WORK/solution"; quiet "$TOFU" init; quiet "$TOFU" test
