#!/usr/bin/env bash
# Lab 14: use the custom provider against the mock HIL controller.
source "$(dirname "$0")/../platform/lib.sh"
source "$REPO/labs/platform/hil.sh"
start_hil
mkdir "$WORK/run"; cp -r "$LAB/solution/." "$WORK/run/"; cd "$WORK/run"
quiet "$TOFU" init

step "create waits until the board is active"
quiet "$TOFU" apply -auto-approve
[[ $(hil "$HIL_ENDPOINT/v1/reservations" | jq -r '.[0].status') == active ]] || die "not active"
no_change

step "a new owner is an in-place update"
quiet "$TOFU" plan -var owner=qa -out=p.tfplan
[[ $("$TOFU" show -json p.tfplan | jq -r '.resource_changes[0].change.actions | join(",")') == update ]] || die "expected update"
quiet "$TOFU" apply p.tfplan

step "import adopts an existing reservation"
id=$(hil "$HIL_ENDPOINT/v1/reservations" | jq -r '.[0].id')
rm terraform.tfstate
quiet "$TOFU" import -var owner=qa hil_board_reservation.target "$id"
no_change -var owner=qa

step "a reservation released out of band is planned for creation"
hil -X DELETE "$HIL_ENDPOINT/v1/reservations/$id"
expect_exit 2 "$TOFU" plan -var owner=qa -detailed-exitcode; expect_text '1 to add'

step "the token never reaches the state"
quiet "$TOFU" apply -auto-approve
! grep -q "$HIL_TOKEN" terraform.tfstate || die "token found in state"
quiet "$TOFU" destroy -auto-approve
[[ $(hil "$HIL_ENDPOINT/v1/reservations") == '[]' ]] || die "reservation leaked"
