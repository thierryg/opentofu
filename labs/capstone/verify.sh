#!/usr/bin/env bash
# Capstone: network + compute stacks, encryption, policy, and fault recovery.
source "$(dirname "$0")/../platform/lib.sh"
source "$REPO/labs/platform/vm.sh"
source "$REPO/labs/platform/hil.sh"
source "$REPO/labs/platform/bao.sh"
need conftest
start_bao; bao POST sys/mounts/transit '{"type":"transit"}'; bao POST transit/keys/capstone '{}' >/dev/null
start_vm_platform otlab26 10.77.26.0/24
start_hil
cp -r "$LAB/solution" "$WORK/compute"; cd "$WORK/compute"; mv "$WORK/contract.json" contract.auto.tfvars.json
quiet "$TOFU" init
on_exit "'$TOFU' -chdir='$PWD' destroy -auto-approve"
gate() { "$TOFU" show -json p.tfplan >plan.json; conftest test --no-color --policy "$REPO/policies" --namespace plan plan.json; }

step "plan, gate, apply the saved plan; the second plan is empty"
quiet "$TOFU" plan -out=p.tfplan; quiet gate; quiet "$TOFU" apply p.tfplan
no_change

step "both VMs answer and the board is reserved"
for role in builder controller; do wait_vm "$("$TOFU" output -json ssh | jq -r ".$role")"; done
[[ $(hil "$HIL_ENDPOINT/v1/reservations" | jq -r '.[0].owner') == otlab26-builder ]] || die "board not reserved"

step "state and plan are encrypted"
[[ $(jq -r 'has("encrypted_data")' terraform.tfstate) == true ]] || die "plaintext state"
grep -q libvirt p.tfplan && die "plaintext plan"

step "the policy refuses to destroy the build cache"
quiet "$TOFU" plan -destroy -out=p.tfplan
expect_exit 1 gate; expect_text 'libvirt_volume.cache'

step "injected fault: a VM and the reservation disappear; one apply repairs them"
virsh -c qemu:///system destroy otlab26-controller >/dev/null
virsh -c qemu:///system undefine otlab26-controller >/dev/null
hil -X DELETE "$HIL_ENDPOINT/v1/reservations/$(hil "$HIL_ENDPOINT/v1/reservations" | jq -r '.[0].id')"
quiet "$TOFU" plan -out=p.tfplan; expect_text '2 to add, 0 to change, 0 to destroy'
quiet gate; quiet "$TOFU" apply p.tfplan; no_change
