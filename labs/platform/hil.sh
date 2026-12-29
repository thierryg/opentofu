# Mock HIL controller and local provider mirror. Sourced by labs.
start_hil() {
  local id port
  need docker jq curl
  [[ -d $REPO/provider-hil/dist ]] || die "build the provider first: make -C provider-hil build"
  docker build -q -t otlab/hil-api:local "$REPO/labs/platform/hil-api" >/dev/null
  start_container id -e HIL_DELAY=1 -p 127.0.0.1::8088 otlab/hil-api:local
  port=$(port_of "$id" 8088)
  export HIL_ENDPOINT="http://127.0.0.1:$port" HIL_TOKEN=lab-only-token
  wait_for curl -fsS "$HIL_ENDPOINT/healthz"
  cp -r "$REPO/provider-hil/dist" "$WORK/hil-mirror"
  chmod +x "$WORK"/hil-mirror/lab.internal/embedded/hil/*/*/*
  cat >"$WORK/hil.tfrc" <<EOF
provider_installation {
  filesystem_mirror {
    path    = "$WORK/hil-mirror"
    include = ["lab.internal/*/*"]
  }
  direct {
    exclude = ["lab.internal/*/*"]
  }
}
EOF
  export TF_CLI_CONFIG_FILE="$WORK/hil.tfrc"
}
hil() { curl -fsS -H "Authorization: Bearer $HIL_TOKEN" "$@"; }
