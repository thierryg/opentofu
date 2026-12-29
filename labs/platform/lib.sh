# Shared helpers for the verify scripts. Source it, do not run it.
# Every script works in a private temporary copy, so the repository stays clean.
set -euo pipefail

TOFU=${TOFU:-tofu}
REPO=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
LAB=$(cd "$(dirname "$0")" && pwd)
WORK=$(mktemp -d "${TMPDIR:-/tmp}/otlab.XXXXXX")
export TF_IN_AUTOMATION=1 TF_INPUT=0 TF_CLI_ARGS="-no-color" CHECKPOINT_DISABLE=1
CLEANUP=()

cleanup() {
  local status=$? i
  set +e
  for ((i = ${#CLEANUP[@]} - 1; i >= 0; i--)); do eval "${CLEANUP[$i]}" >/dev/null 2>&1; done
  if [[ -n ${KEEP_WORK:-} ]]; then echo "work directory kept: $WORK"; else rm -rf "$WORK"; fi
  if ((status)); then echo "FAIL $(basename "$LAB")"; else echo "PASS $(basename "$LAB")"; fi
  exit "$status"
}
trap cleanup EXIT

on_exit() { CLEANUP+=("$1"); }
step() { printf '  - %s\n' "$*"; }
die() { printf '  ! %s\n' "$*" >&2; exit 1; }
need() { local c; for c in "$@"; do command -v "$c" >/dev/null || die "missing command: $c"; done; }

# expect_exit CODE command...: the command must exit with exactly CODE.
expect_exit() {
  local want=$1 got=0; shift
  "$@" >"$WORK/last.log" 2>&1 || got=$?
  [[ $got == "$want" ]] || { tail -30 "$WORK/last.log" >&2; die "exit $got instead of $want: $*"; }
}
# expect_text PATTERN: the last expect_exit output must match (line breaks ignored).
expect_text() { tr '\n' ' ' <"$WORK/last.log" | tr -s ' ' | grep -qE -- "$1" || { cat "$WORK/last.log" >&2; die "output lacks: $1"; }; }
quiet() { expect_exit 0 "$@"; }
no_change() { expect_exit 0 "$TOFU" plan -detailed-exitcode "$@"; }

# start_container NAME-VARIABLE docker-run-arguments...
start_container() {
  local -n ref=$1; shift
  ref=$(docker run -d --rm "$@")
  on_exit "docker rm -fv $ref"
}
port_of() { docker port "$1" "$2/tcp" | head -1 | sed 's/.*://'; }
wait_for() { local i; for ((i = 0; i < 60; i++)); do "$@" >/dev/null 2>&1 && return 0; sleep 0.5; done; die "timeout: $*"; }

# Images are pinned by digest. Update them here and in compose.yaml only.
IMG_POSTGRES=postgres:17-alpine@sha256:84962f84a57fd2e6333de040999ad81cb6497e10bbf428579955fec06c5db325
IMG_OPENBAO=ghcr.io/openbao/openbao:2.7.4@sha256:6e7c059d654591ae0bc342e9d86d7f8e8c63ecc3353d1b7ea9087da302969908
IMG_ZOT=ghcr.io/project-zot/zot-minimal-linux-amd64@sha256:d471b023e81a1654d0c8bc85034d6424a50186af06aeb4f3ea75b69cb75d6568
IMG_TOFU=ghcr.io/opentofu/opentofu:1.13.14-minimal@sha256:4a7279de70791ed245ae136f5434632a18b34443549557d806fde49124806368
