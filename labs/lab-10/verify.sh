#!/usr/bin/env bash
# Lab 10: migrate to PostgreSQL, race two applies, clear a dead client's lock.
source "$(dirname "$0")/../platform/lib.sh"
need docker
start_container pg -e POSTGRES_PASSWORD=lab-only -p 127.0.0.1::5432 "$IMG_POSTGRES"
export PG_CONN_STR="postgres://postgres:lab-only@127.0.0.1:$(port_of "$pg" 5432)/postgres?sslmode=disable"
wait_for docker exec "$pg" psql -h 127.0.0.1 -U postgres -c 'select 1'
sql() { docker exec "$pg" psql -h 127.0.0.1 -U postgres -tAc "$1"; }

cp -r "$LAB/solution/." "$WORK/"; cd "$WORK"
quiet "$TOFU" init; quiet "$TOFU" apply -auto-approve

step "migrate the local state to PostgreSQL"
cp backend.tofu.example backend.tofu
quiet "$TOFU" init -migrate-state -force-copy
[[ $(sql 'select count(*) from lab10.states') == 1 ]] || die "state row missing"
no_change

step "a concurrent plan is refused while an apply holds the lock"
"$TOFU" apply -auto-approve -var hold_seconds=600 >holder.log 2>&1 & holder=$!
wait_for grep -q 'Provisioning with' holder.log
expect_exit 1 "$TOFU" plan; expect_text 'Error acquiring the state lock'

step "advisory locks belong to a session: killing the client frees them"
[[ $(sql "select count(*) from pg_locks where locktype = 'advisory'") -ge 1 ]] || die "no advisory lock"
pkill -KILL -P "$holder" || true
kill -KILL "$holder"; wait "$holder" 2>/dev/null || true
wait_for "$TOFU" plan
[[ $(sql "select count(*) from pg_locks where locktype = 'advisory'") == 0 ]] || die "lock still held"
