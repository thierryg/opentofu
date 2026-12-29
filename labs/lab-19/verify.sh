#!/usr/bin/env bash
# Lab 19: source rules, plan rules, waivers, canary, and built-in linting.
source "$(dirname "$0")/../platform/lib.sh"
need opa conftest jq
P=$REPO/policies
cp -r "$LAB/solution/." "$WORK/"; cd "$WORK"

step "policy unit tests pass"
quiet opa test "$P"

step "the canary is rejected and the real source passes"
cp canary.tofu.txt canary.tofu
expect_exit 1 conftest test --no-color --policy "$P" --namespace source --parser hcl2 canary.tofu
expect_text 'data.external.canary'
rm canary.tofu
quiet conftest test --policy "$P" --namespace source --parser hcl2 main.tofu

step "replacing the cache is blocked"
quiet "$TOFU" init; quiet "$TOFU" apply -auto-approve
quiet "$TOFU" plan -var generation=2 -out=p.tfplan
"$TOFU" show -json p.tfplan >plan.json
expect_exit 1 conftest test --no-color --policy "$P" --namespace plan plan.json
expect_text 'protected-destroy'

step "a dated waiver turns the block into a warning"
jq -n --arg e "$(date -u -d '+1 day' +%FT%TZ)" \
  '{waivers: [{rule: "protected-destroy", address: "terraform_data.cache", expires: $e, owner: "lab"}]}' >waivers.json
quiet conftest test --no-color --policy "$P" --namespace plan --data waivers.json plan.json
expect_text 'waived'

step "EXPERIMENTAL: built-in lint reports an untyped variable"
echo 'variable "untyped" { default = 1 }' >lint.tofu
quiet "$TOFU" validate -lint=all; expect_text 'core:no-type-variable'
