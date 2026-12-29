# Private CA and server certificate for a local registry. Sourced by labs.
# OpenTofu requires HTTPS for OCI registries. SSL_CERT_FILE makes it trust the
# lab CA without touching the system trust store.
make_lab_tls() {
  local dir=$1; mkdir -p "$dir"
  openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -days 2 \
    -subj "/CN=otlab CA" -keyout "$dir/ca.key" -out "$dir/ca.crt" 2>/dev/null
  openssl req -newkey ec -pkeyopt ec_paramgen_curve:P-256 -nodes -subj "/CN=localhost" \
    -keyout "$dir/tls.key" -out "$dir/tls.csr" 2>/dev/null
  openssl x509 -req -in "$dir/tls.csr" -CA "$dir/ca.crt" -CAkey "$dir/ca.key" -CAcreateserial -days 2 \
    -extfile <(printf 'subjectAltName=DNS:localhost,IP:127.0.0.1') -out "$dir/tls.crt" 2>/dev/null
}

# start_registry VAR: run Zot with TLS on a random loopback port.
start_registry() {
  local -n reg=$1; local id conf="$WORK/zot-conf"
  make_lab_tls "$conf"
  jq '.http.tls = {cert: "/etc/zot/tls.crt", key: "/etc/zot/tls.key"}' "$REPO/labs/platform/zot.json" >"$conf/config.json"
  id=$(docker create --rm -p 127.0.0.1::5000 "$IMG_ZOT" serve /etc/zot/config.json)
  on_exit "docker rm -fv $id"
  # docker cp instead of a bind mount: it also works with a remote daemon.
  chmod 644 "$conf"/*
  docker cp -q "$conf/." "$id:/etc/zot/"; docker start "$id" >/dev/null
  reg="localhost:$(port_of "$id" 5000)"
  export SSL_CERT_FILE="$conf/ca.crt"
  # ORAS falls back to plain HTTP for "localhost" unless told otherwise.
  export ORAS_FLAGS=--plain-http=false ORAS_TO_FLAGS=--to-plain-http=false
  wait_for curl -fsS --cacert "$conf/ca.crt" "https://$reg/v2/"
}
