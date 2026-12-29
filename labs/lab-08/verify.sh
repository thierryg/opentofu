#!/usr/bin/env bash
# Lab 08: address stability, prevent_destroy, destroy = false, enabled.
source "$(dirname "$0")/../platform/lib.sh"
need jq
cp -r "$LAB/start" "$LAB/solution" "$WORK/"
actions() { "$TOFU" show -json p.tfplan | jq -r '[.resource_changes[] | select(.change.actions != ["no-op"])] | length'; }

cd "$WORK/start"; quiet "$TOFU" init; quiet "$TOFU" apply -auto-approve
step "count: removing the middle board touches two resources"
quiet "$TOFU" plan -var 'boards=["imx8mp","visionfive2"]' -out=p.tfplan
[[ $(actions) == 2 ]] || die "expected 2 changes, got $(actions)"

cd "$WORK/solution"; quiet "$TOFU" init; quiet "$TOFU" apply -auto-approve
step "for_each: the same edit touches only the removed board"
quiet "$TOFU" plan -var 'boards=["imx8mp","visionfive2"]' -out=p.tfplan
[[ $(actions) == 1 ]] || die "expected 1 change, got $(actions)"

step "production blocks destruction of the database"
rm -f terraform.tfstate*; export TF_VAR_environment=production
quiet "$TOFU" apply -auto-approve
expect_exit 1 "$TOFU" destroy -auto-approve
expect_text 'prevent_destroy'
"$TOFU" state list | grep -q debug_shell && die "debug_shell must be disabled"

step "development: destroy succeeds, forgets the cache, and exits 1"
rm -f terraform.tfstate*; export TF_VAR_environment=development
quiet "$TOFU" apply -auto-approve
expect_exit 1 "$TOFU" destroy -auto-approve
[[ -z $("$TOFU" state list) ]] || die "state is not empty"

step "-suppress-forget-errors turns that into exit code 0"
quiet "$TOFU" apply -auto-approve
quiet "$TOFU" destroy -auto-approve -suppress-forget-errors
