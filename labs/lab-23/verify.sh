#!/usr/bin/env bash
# Lab 23: OpenTofu creates the VM, Ansible configures it.
source "$(dirname "$0")/../platform/lib.sh"
source "$REPO/labs/platform/vm.sh"
need ansible-playbook
start_vm_platform otlab23 10.77.23.0/24
cp -r "$LAB/solution" "$WORK/solution"; cd "$WORK/solution"
quiet "$TOFU" init
on_exit "'$TOFU' -chdir='$PWD' destroy -auto-approve -var-file='$WORK/contract.json'"

step "create the VM and wait for cloud-init, not only for the SSH port"
quiet "$TOFU" apply -auto-approve -var-file="$WORK/contract.json"
"$TOFU" output -raw ansible_inventory >inventory.json
target=deploy@$(jq -r '.hardened.hosts[].ansible_host' inventory.json)
wait_vm "$target"

step "harden with Ansible"
export ANSIBLE_HOST_KEY_CHECKING=False ANSIBLE_NOCOLOR=1 ANSIBLE_PRIVATE_KEY_FILE=$WORK/id_lab
quiet ansible-playbook -i inventory.json harden.yaml
vm_ssh "$target" sudo sshd -T | grep -qx 'allowtcpforwarding no' || die "policy not active"

step "both tools are idempotent and neither undoes the other"
quiet ansible-playbook -i inventory.json harden.yaml; expect_text 'changed=0'
no_change -var-file="$WORK/contract.json"
