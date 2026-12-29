#!/usr/bin/env bash
# Lab 04: saved plan workflow and exit codes.
source "$(dirname "$0")/../platform/lib.sh"
need jq
cp -r "$LAB/solution/." "$WORK/"; cd "$WORK"
quiet "$TOFU" init

step "exit code 2 announces changes, and the plan is saved"
expect_exit 2 "$TOFU" plan -detailed-exitcode -out=p.tfplan -json-into=plan-events.json
jq -es 'map(select(.type == "change_summary")) | length == 1' plan-events.json >/dev/null || die "no JSON summary"
[[ $("$TOFU" show -json p.tfplan | jq -r '.resource_changes[0].change.actions[0]') == create ]] || die "expected create"

step "the saved plan applies, then the plan is empty (exit code 0)"
quiet "$TOFU" apply p.tfplan
no_change

step "a stale plan is refused"
quiet "$TOFU" plan -var release=a -out=a.tfplan
quiet "$TOFU" apply -auto-approve -var release=b
expect_exit 1 "$TOFU" apply a.tfplan
expect_text 'Saved plan is stale'
