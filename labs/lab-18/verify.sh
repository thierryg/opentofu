#!/usr/bin/env bash
# Lab 18: "plan" executes code. Show it with a canary, then block it twice.
# Everything stays on loopback and a private Docker network.
source "$(dirname "$0")/../platform/lib.sh"
need docker conftest
IMG_PY=python:3.13-slim-bookworm@sha256:e7eb637a371cde6969075753238611dfda78dc9eeea4b5790708ebf4f1addee7
unset TF_PLUGIN_CACHE_DIR # The cache uses symlinks that a container cannot follow.
cp -r "$LAB/start/." "$WORK/"; cd "$WORK"
quiet "$TOFU" init

net=otlab18-$$
docker network create --internal --subnet "${LAB_SUBNET:-10.77.250.0/28}" "$net" >/dev/null; on_exit "docker network rm $net"
start_container sink --network "$net" --name "$net-sink" "$IMG_PY" python3 -u -m http.server 8000
leaks() { docker logs "$sink" 2>&1 | grep -c "$1" || true; }

# plan_in NETWORK CANARY: run the plan job in a container on that network.
plan_in() {
  local id
  id=$(docker create --rm --network "$1" -w /work -e LAB_CANARY="$2" -e LAB_SINK="http://$net-sink:8000" \
    -e CHECKPOINT_DISABLE=1 "$IMG_PY" /usr/local/bin/tofu plan -no-color)
  docker cp -q "$(readlink -f "$(command -v "$TOFU")")" "$id:/usr/local/bin/tofu"
  docker cp -qL "$WORK/." "$id:/work/"
  docker start -a "$id"
}
wait_for docker exec "$sink" python3 -c 'import urllib.request as u; u.urlopen("http://127.0.0.1:8000")'

step "a plan with network access leaks the canary, with no approval and no apply"
quiet plan_in "$net" canary-open
[[ $(leaks canary-open) -ge 1 ]] || die "the demonstration did not run"

step "control 1: the source policy rejects the pull request before planning"
expect_exit 1 conftest test --no-color --policy "$REPO/policies" --namespace source --parser hcl2 main.tofu
expect_text 'data.external.version'

step "control 2: a plan job without network cannot send anything"
quiet plan_in none canary-isolated
[[ $(leaks canary-isolated) == 0 ]] || die "canary escaped"
