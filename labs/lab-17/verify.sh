#!/usr/bin/env bash
# Lab 17: sensitive values reach state and plan; ephemeral values do not.
source "$(dirname "$0")/../platform/lib.sh"
source "$REPO/labs/platform/bao.sh"
need unzip
start_bao
export VAULT_ADDR=$BAO_ADDR VAULT_TOKEN=$BAO_TOKEN
cp -r "$LAB/start" "$LAB/solution" "$WORK/"
stored() { bao GET secret/data/db | jq -r .data.data.password; }
leaks() { local f; for f in "$@"; do if { unzip -p "$f" 2>/dev/null || cat "$f"; } | grep -qF -- "$(stored)"; then return 0; fi; done; return 1; }

step "sensitive variable: the password is in the plan and in the state"
cd "$WORK/start"; quiet "$TOFU" init
export TF_VAR_db_password="lab-Pa55-$RANDOM$RANDOM"
quiet "$TOFU" plan -out=p.tfplan; quiet "$TOFU" apply p.tfplan
leaks terraform.tfstate || die "expected the password in state"
"$TOFU" show -json p.tfplan >plan.json; leaks plan.json || die "expected the password in the plan"
quiet "$TOFU" destroy -auto-approve; unset TF_VAR_db_password

step "ephemeral and write-only: stored in OpenBao, absent from plan and state"
cd "$WORK/solution"; quiet "$TOFU" init
quiet "$TOFU" plan -out=p.tfplan; quiet "$TOFU" apply p.tfplan
first=$(stored); [[ ${#first} == 32 ]] || die "password not stored"
"$TOFU" show -json p.tfplan >plan.json
leaks terraform.tfstate p.tfplan plan.json && die "password leaked"

step "no rotation without a version change, rotation with one"
no_change; [[ $(stored) == "$first" ]] || die "unexpected rotation"
quiet "$TOFU" apply -auto-approve -var password_version=2
[[ $(stored) != "$first" ]] || die "password not rotated"
