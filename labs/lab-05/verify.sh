#!/usr/bin/env bash
# Lab 05: typed variables, cross-variable validation, custom conditions.
source "$(dirname "$0")/../platform/lib.sh"
need jq
cp -r "$LAB/solution/." "$WORK/"; cd "$WORK"
quiet "$TOFU" init

step "the default topology applies"
quiet "$TOFU" apply -auto-approve
[[ $("$TOFU" output -json inventory | jq -r .hil) == 10.77.0.12 ]] || die "wrong address"

step "a host index outside the subnet is rejected"
expect_exit 1 "$TOFU" plan -var subnet=10.77.0.0/29
expect_text 'does not fit in the subnet'

step "duplicate addresses are rejected"
expect_exit 1 "$TOFU" plan -var 'nodes={a={role="build",host_index=5},b={role="cache",host_index=5}}'
expect_text 'share the same host_index'

step "the memory precondition stops the plan"
expect_exit 1 "$TOFU" plan -var memory_budget_mib=4096
expect_text 'more memory than the hypervisor budget'

step "the postcondition catches the gateway address"
expect_exit 1 "$TOFU" apply -auto-approve -var 'nodes={gw={role="build",host_index=1}}'
expect_text 'uses the gateway address'
