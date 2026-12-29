#!/usr/bin/env bash
# Lab 09: plaintext secrets in state, serial and lineage guards, rebuild.
source "$(dirname "$0")/../platform/lib.sh"
need jq
cp -r "$LAB/solution/." "$WORK/"; cd "$WORK"
quiet "$TOFU" init; quiet "$TOFU" apply -auto-approve

step "the output is masked, the state is not"
"$TOFU" output | grep -q '<sensitive>' || die "output is not masked"
password=$(jq -r '.resources[] | select(.type == "random_password") | .instances[0].attributes.result' terraform.tfstate)
[[ ${#password} == 24 ]] || die "password not found in state"

step "state push refuses an older serial and a foreign lineage"
"$TOFU" state pull >good.json
jq '.serial -= 1 | .outputs = {}' good.json >old.json
expect_exit 1 "$TOFU" state push old.json; expect_text 'serial'
jq '.lineage = "00000000-0000-0000-0000-000000000000" | .serial += 1' good.json >foreign.json
expect_exit 1 "$TOFU" state push foreign.json; expect_text 'lineage'

step "after losing the state, import recovers the password"
host=$("$TOFU" output -raw host)
rm -f terraform.tfstate terraform.tfstate.backup
quiet "$TOFU" import random_password.db "$password"
[[ $("$TOFU" state pull | jq -r '.resources[0].instances[0].attributes.result') == "$password" ]] || die "wrong password"

step "random_pet has no import support: only the state backup brings it back"
expect_exit 1 "$TOFU" import random_pet.host "$host"
quiet "$TOFU" state push -force good.json
no_change
