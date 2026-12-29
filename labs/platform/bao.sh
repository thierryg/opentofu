# OpenBao in dev mode (in memory, plain HTTP, loopback only). Sourced by labs.
start_bao() {
  local id
  need docker curl jq
  start_container id -e BAO_DEV_ROOT_TOKEN_ID=lab-root -p 127.0.0.1::8200 "$IMG_OPENBAO" \
    server -dev -dev-listen-address=0.0.0.0:8200
  export BAO_ADDR="http://127.0.0.1:$(port_of "$id" 8200)" BAO_TOKEN=lab-root
  wait_for curl -fsS "$BAO_ADDR/v1/sys/health"
}
# bao METHOD PATH [JSON]
bao() { curl -fsS -H "X-Vault-Token: $BAO_TOKEN" -X "$1" ${3:+-d "$3"} "$BAO_ADDR/v1/$2"; }
