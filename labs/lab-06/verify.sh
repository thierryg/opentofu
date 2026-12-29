#!/usr/bin/env bash
# Lab 06: unknown values in for_each and count.
source "$(dirname "$0")/../platform/lib.sh"
cp -r "$LAB/start" "$LAB/solution" "$WORK/"

cd "$WORK/start"; quiet "$TOFU" init
step "the starting point fails because its keys are unknown"
expect_exit 1 "$TOFU" plan
expect_text 'Invalid for_each argument'

cd "$WORK/solution/static-keys"; quiet "$TOFU" init
step "static keys make the plan complete"
quiet "$TOFU" plan; expect_text '4 to add'

cd "$WORK/solution/type-hints"; quiet "$TOFU" init
step "type hints make count and the output known during the plan"
quiet "$TOFU" plan; expect_text '2 to add'; expect_text 'console_is_tcp = true'
quiet "$TOFU" apply -auto-approve

step "without the hint, the same count cannot be planned"
rm -rf .terraform terraform.tfstate
sed -i 's/assumestringprefix(assumenotnull(local.doc.console), "tcp:..")/local.raw.console/' main.tofu
quiet "$TOFU" init
expect_exit 1 "$TOFU" plan; expect_text 'Invalid count argument'

step "a broken promise fails during apply, not during plan"
cp "$LAB/solution/type-hints/main.tofu" . && sed -i 's#"tcp://hil#"udp://hil#' main.tofu
quiet "$TOFU" plan
expect_exit 1 "$TOFU" apply -auto-approve
