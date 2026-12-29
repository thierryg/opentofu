#!/usr/bin/env bash
# Lab 07: graph, cycles, parallelism, and an interrupted apply.
source "$(dirname "$0")/../platform/lib.sh"
need jq
cp -r "$LAB/start" "$LAB/solution" "$WORK/"

step "the starting configuration contains a cycle"
cd "$WORK/start"; quiet "$TOFU" init
expect_exit 1 "$TOFU" validate; expect_text 'Cycle: '

cd "$WORK/solution"; quiet "$TOFU" init
step "the graph shows the network before the nodes"
"$TOFU" graph >graph.dot; grep -q 'terraform_data.node.*->.*terraform_data.network' graph.dot || die "edge missing"

step "parallelism 6 is faster than parallelism 1"
SECONDS=0; quiet "$TOFU" apply -auto-approve -parallelism=1; serial=$SECONDS
quiet "$TOFU" destroy -auto-approve
SECONDS=0; quiet "$TOFU" apply -auto-approve -parallelism=6; parallel=$SECONDS
step "measured: ${serial}s against ${parallel}s"
((parallel + 2 < serial)) || die "no speedup"
quiet "$TOFU" destroy -auto-approve

completed() { grep -c 'Creation complete' "$1" || true; }
wait_for_completed() { local i; for ((i = 0; i < 60; i++)); do (($(completed "$1") >= 3)) && return; sleep 0.2; done; die "apply too slow"; }

step "SIGINT: running operations finish and the state is written"
"$TOFU" apply -auto-approve -parallelism=1 >int.log 2>&1 & pid=$!
wait_for_completed int.log
kill -INT "$pid"; wait "$pid" 2>/dev/null || true
kept=$("$TOFU" state list | wc -l)
((kept >= 3 && kept < 8)) || die "unexpected state size $kept"
tainted=$("$TOFU" state pull | jq '[.resources[].instances[] | select(.status == "tainted")] | length')
step "state holds $kept of 8 resources, $tainted tainted; the next apply finishes the work"
quiet "$TOFU" apply -auto-approve; expect_text "Resources: $((8 - kept + tainted)) added, 0 changed, $tainted destroyed"
quiet "$TOFU" destroy -auto-approve

step "SIGKILL: completed work that was not persisted yet is lost"
"$TOFU" apply -auto-approve -parallelism=1 >kill.log 2>&1 & pid=$!
wait_for_completed kill.log
kill -KILL "$pid"; wait "$pid" 2>/dev/null || true
finished=$(completed kill.log) kept=$("$TOFU" state list | wc -l)
step "log shows $finished finished resources, state holds $kept"
((kept < finished)) || die "expected lost work"
