#!/usr/bin/env bash
# Lab 03: observe the provider process, its socket, and the RPC sequence.
source "$(dirname "$0")/../platform/lib.sh"
need strace
cp -r "$LAB/solution/." "$WORK/"; cd "$WORK"
quiet "$TOFU" init

step "the provider is a child process that serves a Unix socket"
quiet strace -f -qq -e trace=execve,bind,connect -o strace.log "$TOFU" plan
grep -qE 'execve\(".*terraform-provider-random' strace.log || die "no provider execve"
grep -qE 'bind\(.*AF_UNIX.*plugin' strace.log || die "no plugin socket"

step "the trace log shows schema, configure, and plan calls in order"
TF_LOG=trace TF_LOG_PATH=trace.log quiet "$TOFU" plan
for rpc in GetProviderSchema ConfigureProvider PlanResourceChange; do
  grep -q "$rpc" trace.log || die "missing RPC $rpc"
done
