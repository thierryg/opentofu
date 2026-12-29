#!/usr/bin/env bash
# Lab 16: encrypt, enforce, roll over to OpenBao, rotate, lose a key, replay.
source "$(dirname "$0")/../platform/lib.sh"
source "$REPO/labs/platform/bao.sh"
start_bao
bao POST sys/mounts/transit '{"type":"transit"}'; bao POST transit/keys/tofu-state '{}' >/dev/null
mkdir "$WORK/run"; cp -r "$LAB/start/." "$WORK/run/"; cd "$WORK/run"
use() { cp "$LAB/solution/$1" encryption.tofu; }
secret_in() { grep -qF -- "$password" "$1"; }

quiet "$TOFU" init; quiet "$TOFU" apply -auto-approve
password=$(jq -r '.resources[0].instances[0].attributes.result' terraform.tfstate)
secret_in terraform.tfstate || die "expected a plaintext state at the start"

step "migrate the plaintext state to a passphrase"
export TF_VAR_state_passphrase=lab-only-long-passphrase
use 1-migrate.tofu.txt; quiet "$TOFU" init -reconfigure
quiet "$TOFU" apply -auto-approve
secret_in terraform.tfstate && die "state still in plaintext"
[[ $(jq -r 'has("encrypted_data") and has("serial") and has("lineage")' terraform.tfstate) == true ]] || die "unexpected envelope"

step "enforce: a plaintext state is now refused"
use 2-enforce.tofu.txt; no_change
cp terraform.tfstate enc.json; "$TOFU" state pull >plain.json
cp plain.json terraform.tfstate; expect_exit 1 "$TOFU" plan; cp enc.json terraform.tfstate

step "a wrong passphrase cannot read the state"
TF_VAR_state_passphrase=wrong-passphrase-wrong expect_exit 1 "$TOFU" plan
expect_text '[Dd]ecrypt'

step "roll over to OpenBao Transit, then drop the passphrase"
use 3-openbao-rollover.tofu.txt; quiet "$TOFU" apply -auto-approve
# An apply without changes may not rewrite the state, so force one write.
"$TOFU" state pull | jq '.serial += 1' >bump.json; quiet "$TOFU" state push bump.json
unset TF_VAR_state_passphrase
use 4-openbao-enforced.tofu.txt; no_change

step "rotate the transit key: old data stays readable, new writes use version 2"
bao POST transit/keys/tofu-state/rotate '{}' >/dev/null
no_change
"$TOFU" state pull | jq '.serial += 1' >bump.json; quiet "$TOFU" state push bump.json
jq -r '.meta | to_entries[].value | @base64d | fromjson | .ciphertext | @base64d' terraform.tfstate | grep -q '^vault:v2:' || die "not wrapped with version 2"

step "replay: an older encrypted state decrypts without any error"
cp terraform.tfstate old.json
quiet "$TOFU" apply -auto-approve -replace=random_password.db
cp old.json terraform.tfstate
no_change
step "encryption did not detect the replay; versioned storage and serial checks must"

step "losing the key loses the state"
bao POST transit/keys/tofu-state/config '{"deletion_allowed":true}' >/dev/null
bao DELETE transit/keys/tofu-state
expect_exit 1 "$TOFU" plan
