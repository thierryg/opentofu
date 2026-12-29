#!/usr/bin/env bash
# Lab 12: refactor into a module and split the state without any destroy.
source "$(dirname "$0")/../platform/lib.sh"
need jq
cp -r "$LAB/start" "$LAB/solution" "$WORK/"
destructive() { "$TOFU" show -json p.tfplan | jq '[.resource_changes[].change.actions[] | select(. == "create" or . == "delete" or . == "update")] | length'; }

cd "$WORK/start"; quiet "$TOFU" init; quiet "$TOFU" apply -auto-approve
net=$("$TOFU" state show terraform_data.net | awk '$1 == "id" {gsub(/"/, "", $3); print $3}')
builder=$("$TOFU" state show terraform_data.vm_builder | awk '$1 == "id" {gsub(/"/, "", $3); print $3}')

step "adopt the network in its own state"
cd "$WORK/solution/network"; export TF_VAR_network_id=$net
quiet "$TOFU" init; quiet "$TOFU" plan -out=p.tfplan
[[ $(destructive) == 0 ]] || die "import plan is not neutral"
quiet "$TOFU" apply p.tfplan

step "move the nodes into the module and forget the network"
cd "$WORK/solution/compute"; cp "$WORK/start/terraform.tfstate" .
quiet "$TOFU" init; quiet "$TOFU" plan -out=p.tfplan
[[ $(destructive) == 0 ]] || die "refactoring plan is not neutral"
quiet "$TOFU" apply p.tfplan

step "identity is preserved and both plans are empty"
"$TOFU" state show 'module.node["builder"].terraform_data.vm' | grep -q "$builder" || die "builder was recreated"
no_change
cd "$WORK/solution/network"; no_change
