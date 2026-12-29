#!/usr/bin/env bash
# Lab 24: Yocto-style builder with a cache that survives a rebuild, plus a board.
source "$(dirname "$0")/../platform/lib.sh"
source "$REPO/labs/platform/vm.sh"
source "$REPO/labs/platform/hil.sh"
start_vm_platform otlab24 10.77.24.0/24
start_hil
cp -r "$LAB/solution" "$WORK/solution"; cd "$WORK/solution"
quiet "$TOFU" init
# The lab ends, so the cleanup lifts the protection in its private copy.
on_exit "cd '$PWD' && sed -i 's/prevent_destroy = true/prevent_destroy = false/' main.tofu && '$TOFU' destroy -auto-approve -var-file='$WORK/contract.json'"
apply() { quiet "$TOFU" apply -auto-approve -var-file="$WORK/contract.json" "$@"; target=$("$TOFU" output -raw builder); wait_vm "$target"; }

step "deploy the builder, format the cache, and store an object in it"
apply
vm_ssh "$target" 'sudo mkfs.ext4 -q -L sstate /dev/vdc && sudo mount /dev/vdc /mnt && echo object-42 | sudo tee /mnt/marker && sudo umount /mnt' >/dev/null

step "the board is reserved for this builder"
[[ $(hil "$HIL_ENDPOINT/v1/reservations" | jq -r '.[0].owner') == otlab24-builder-g1 ]] || die "wrong owner"

step "rebuild the builder: the cache content survives"
apply -var builder_generation=2
[[ $(vm_ssh "$target" 'sudo mount /dev/vdc /mnt && cat /mnt/marker && hostname' | xargs) == "object-42 otlab24-builder-g2" ]] || die "cache lost"

step "destroying the cache is refused"
expect_exit 1 "$TOFU" destroy -auto-approve -var-file="$WORK/contract.json" -var builder_generation=2
expect_text 'prevent_destroy'
