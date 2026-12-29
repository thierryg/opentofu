#!/usr/bin/env bash
# Verify the workstation before Day 1. Prints every problem, then exits 1 if any.
set -uo pipefail
bad=0
ok() { printf 'ok    %s\n' "$*"; }
ko() { printf 'MISS  %s\n' "$*"; bad=1; }
note() { printf 'note  %s\n' "$*"; }

for c in tofu docker jq curl openssl zip unzip strace git python3 ssh; do
  if command -v "$c" >/dev/null; then ok "$c"; else ko "$c"; fi
done
for c in opa conftest oras virsh ansible-playbook dot terraform; do
  if command -v "$c" >/dev/null; then ok "$c"; else note "$c missing: needed by some labs only"; fi
done
have=$(tofu version 2>/dev/null | sed -n '1s/.* v//p')
if [[ $(printf '%s\n' 1.13.14 "${have:-0}" | sort -V | head -1) == 1.13.14 ]]; then ok "OpenTofu $have"; else ko "OpenTofu ${have:-none}: 1.13.14 or later is required"; fi
docker info >/dev/null 2>&1 && ok "Docker daemon" || ko "Docker daemon is not reachable"
[[ -w /dev/kvm ]] && ok "KVM" || note "no KVM access: Labs 23, 24, and the capstone cannot run"
virsh -c qemu:///system uri >/dev/null 2>&1 && ok "libvirt system socket" || note "no access to qemu:///system"
[[ -r ${LAB_BASE_IMAGE:-} ]] && ok "base image" || note "LAB_BASE_IMAGE is not set: see labs/README.md"
free_gib=$(df --output=avail -BG "${TMPDIR:-/tmp}" | tail -1 | tr -dc 0-9)
((free_gib >= 10)) && ok "$free_gib GiB free" || ko "only $free_gib GiB free in ${TMPDIR:-/tmp}"
exit "$bad"
