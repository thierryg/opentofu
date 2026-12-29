#!/usr/bin/env bash
# Lab 11: publish two module versions to an OCI registry and upgrade a consumer.
source "$(dirname "$0")/../platform/lib.sh"
source "$REPO/labs/platform/tls.sh"
need docker oras zip jq openssl curl
start_registry registry
cp -r "$LAB/solution/." "$WORK/"; cd "$WORK"

step "publish 1.0.0 and 2.0.0; a published version is immutable"
quiet ./publish.sh module-v1 "$registry/modules/node" 1.0.0
quiet ./publish.sh module-v2 "$registry/modules/node" 2.0.0
expect_exit 1 ./publish.sh module-v2 "$registry/modules/node" 1.0.0
expect_text 'refusing to overwrite'

cd consumer
step "deploy with 1.0.0"
sed "s/REGISTRY/$registry/" v1.tofu.txt >main.tofu
quiet "$TOFU" init; quiet "$TOFU" apply -auto-approve

step "upgrade to 2.0.0 without recreating anything"
sed "s/REGISTRY/$registry/" v2.tofu.txt >main.tofu
quiet "$TOFU" init -upgrade; quiet "$TOFU" plan -out=p.tfplan
[[ $("$TOFU" show -json p.tfplan | jq -r '.resource_changes[].change.actions[]') == no-op ]] || die "upgrade is not neutral"
quiet "$TOFU" apply p.tfplan
"$TOFU" state list | grep -qx 'module.node.terraform_data.this' || die "resource not moved"

step "pin by digest"
digest=$(oras resolve $ORAS_FLAGS "$registry/modules/node:2.0.0")
sed -i "s/?tag=2.0.0/?digest=$digest/" main.tofu
quiet "$TOFU" init -upgrade; no_change
