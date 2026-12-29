#!/usr/bin/env bash
# Lab 20: run the pipeline scripts, then attack the plan artifact.
# This checks the scripts, not the Forgejo or GitLab workflow files.
source "$(dirname "$0")/../platform/lib.sh"
need conftest jq sha256sum
export TOFU POLICIES=$REPO/policies COMMIT=1111111 TF_CLI_ARGS=
cp -r "$LAB/solution/." "$WORK/"; cd "$WORK"; mkdir out
quiet "$TOFU" -chdir=infra init; rm -rf infra/.terraform
sha() { jq -r .sha256 out/manifest.json; }

step "planning without encryption is refused"
expect_exit 1 ci/plan.sh out; expect_text 'encryption is mandatory'
export TF_ENCRYPTION='key_provider "pbkdf2" "ci" { passphrase = "lab-only-long-passphrase" }
method "aes_gcm" "ci" { keys = key_provider.pbkdf2.ci }
plan {
  method   = method.aes_gcm.ci
  enforced = true
}'

step "plan, gate, approve the digest, apply"
quiet ci/plan.sh out; quiet ci/gate.sh out
[[ ! -e out/plan.json ]] || die "plaintext plan left behind"
APPROVED_SHA256=$(sha) quiet ci/apply.sh out; expect_text 'Apply complete'

step "a modified plan, another commit, and an expired plan are refused"
export TF_VAR_release=r2
quiet ci/plan.sh out; quiet ci/gate.sh out; approved=$(sha)
cp out/p.tfplan good.tfplan; echo x >>out/p.tfplan
APPROVED_SHA256=$approved expect_exit 3 ci/apply.sh out; expect_text 'digest differs'
cp good.tfplan out/p.tfplan
COMMIT=2222222 APPROVED_SHA256=$approved expect_exit 3 ci/apply.sh out; expect_text 'another commit'
MAX_AGE=-1 APPROVED_SHA256=$approved expect_exit 3 ci/apply.sh out; expect_text 'expired'
APPROVED_SHA256=$approved quiet ci/apply.sh out

step "the gate stops a plan that destroys the artifacts store"
TF_VAR_release=bad quiet ci/plan.sh out
expect_exit 1 ci/gate.sh out; expect_text 'protected-destroy'
