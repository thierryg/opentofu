# Isolated libvirt network and storage pool for the VM labs. Sourced by labs.
# LAB_BASE_IMAGE: verified Debian 12 genericcloud qcow2 image.
start_vm_platform() {
  VM_PREFIX=$1 VM_SUBNET=$2
  need virsh ssh ssh-keygen jq
  [[ -r ${LAB_BASE_IMAGE:-} ]] || die "set LAB_BASE_IMAGE to a Debian 12 genericcloud qcow2 image"
  cp -r "$REPO/labs/platform/network" "$WORK/network"
  cp -r "$REPO/modules" "$WORK/modules"
  export TF_VAR_prefix=$VM_PREFIX TF_VAR_subnet=$VM_SUBNET TF_VAR_base_image=$LAB_BASE_IMAGE
  quiet "$TOFU" -chdir="$WORK/network" init
  on_exit "'$TOFU' -chdir='$WORK/network' destroy -auto-approve"
  quiet "$TOFU" -chdir="$WORK/network" apply -auto-approve
  "$TOFU" -chdir="$WORK/network" output -json contract | jq '{contract: .}' >"$WORK/contract.json"
  ssh-keygen -q -t ed25519 -N '' -C otlab -f "$WORK/id_lab"
  export TF_VAR_ssh_public_key; TF_VAR_ssh_public_key=$(cat "$WORK/id_lab.pub")
}
SSH_OPTS=(-o BatchMode=yes -o ConnectTimeout=2 -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o LogLevel=ERROR)
vm_ssh() { ssh -i "$WORK/id_lab" "${SSH_OPTS[@]}" "$@"; }
wait_vm() { wait_for vm_ssh "$1" true; vm_ssh "$1" cloud-init status --wait >/dev/null; }
