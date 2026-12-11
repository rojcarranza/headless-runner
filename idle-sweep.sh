#!/usr/bin/env bash
# idle-sweep.sh - run every 10 minutes by the idle-sweep stage's launch agent.
# It lightens a work computer that nobody is using, in two independent parts:
#
#   window  An Infinitary window of this user nobody uses is closed.
#   rancher Rancher Desktop's VM is stopped after 30 idle minutes.
#
# Each action prints one line (the agent's log). A reading it cannot make
# means no action. Needs no password; `./idle-sweep.sh` runs it by hand.
# shellcheck source=lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=lib/window.sh
. "$HR_ROOT/lib/window.sh"
set +e

IDLE_STATE="$HR_STATE/idle-sweep"
IDLE_COUNT="$IDLE_STATE/rancher-idle-count"
WINDOW_IDLE_SECONDS="${HR_WINDOW_IDLE_SECONDS:-3600}"
RANCHER_IDLE_CHECKS="${HR_RANCHER_IDLE_CHECKS:-3}"
# The tests name a kill that records, as a stand-in cannot replace the builtin.
KILL="${HR_KILL:-kill}"
RD_BIN="${HR_RD_BIN:-$HOME/.rd/bin}"
TEST_PG=praiselineup-test-pg

log() { printf '%s idle-sweep: %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$*"; }

# hid_idle_seconds: seconds since the last keyboard or mouse input (ioreg gives
# nanoseconds). Nothing when it cannot be read.
hid_idle_seconds() {
  ioreg -c IOHIDSystem 2> /dev/null | awk '/"HIDIdleTime"/ { n = $NF; if (n ~ /^[0-9]+$/) { print int(n / 1000000000); exit } }'
}

sweep_window() {
  local pids console idle why pid
  pids="$(window_pids)"
  [ -n "$pids" ] || return 0
  console="$(stat -f%Su /dev/console 2> /dev/null)"
  [ -n "$console" ] || return 0
  if [ "$console" != "$HR_NAME" ]; then
    why="$console is at the screen, not $HR_NAME"
  else
    idle="$(hid_idle_seconds)"
    [ -n "$idle" ] || return 0
    [ "$idle" -ge "$WINDOW_IDLE_SECONDS" ] || return 0
    why="no keyboard or mouse input for $((idle / 60)) minutes"
  fi
  for pid in $pids; do
    if "$KILL" -TERM "$pid" 2> /dev/null; then
      log "closed the Infinitary window (pid $pid, SIGTERM): $why"
    else
      log "could not stop the Infinitary window (pid $pid)"
    fi
  done
}

rancher_runs() {
  pgrep -u "$(id -u)" -f 'Rancher Desktop\.app/Contents/MacOS/Rancher Desktop( |$)' > /dev/null 2>&1
}

# bounded SECONDS COMMAND...: COMMAND's output, cut off after SECONDS, so a
# Docker that accepts a connection and never answers cannot hold the sweep.
bounded() {
  local secs="$1" out pid i
  shift
  out="$(mktemp)" || return 1
  "$@" > "$out" 2> /dev/null &
  pid=$!
  for ((i = 0; i < secs * 50; i++)); do
    kill -0 "$pid" 2> /dev/null || break
    sleep 0.02
  done
  if kill -0 "$pid" 2> /dev/null; then
    kill -TERM "$pid" 2> /dev/null
    rm -f "$out"
    return 1
  fi
  wait "$pid"
  local rc=$?
  cat "$out"
  rm -f "$out"
  return "$rc"
}

# rancher_state: "busy" when something uses the VM, "idle" when nothing does,
# "unknown" when a reading failed. Used: a container other than the test
# Postgres runs, that Postgres has a client backend other than the reading's
# own, or a script that starts or holds it runs. Databases left by killed runs
# are never looked at.
rancher_state() {
  local docker="$RD_BIN/docker" names n clients
  names="$(bounded 20 "$docker" ps --format '{{.Names}}')" || { echo unknown; return; }
  while IFS= read -r n; do
    [ -z "$n" ] || [ "$n" = "$TEST_PG" ] || { echo busy; return; }
  done <<< "$names"
  if grep -qx "$TEST_PG" <<< "$names"; then
    clients="$(bounded 20 "$docker" exec "$TEST_PG" psql -U pl -d postgres -Atc \
      "select count(*) from pg_stat_activity where backend_type = 'client backend' and pid <> pg_backend_pid()")" || { echo unknown; return; }
    [[ "$clients" =~ ^[0-9]+$ ]] || { echo unknown; return; }
    [ "$clients" = 0 ] || { echo busy; return; }
  fi
  if pgrep -f 'with_local_server\.sh|run-tests\.sh|test-db\.sh' > /dev/null 2>&1; then
    echo busy
    return
  fi
  echo idle
}

sweep_rancher() {
  local count state
  if ! rancher_runs || ! bounded 20 "$RD_BIN/docker" info > /dev/null; then
    rm -f "$IDLE_COUNT"
    return 0
  fi
  state="$(rancher_state)"
  if [ "$state" != idle ]; then
    rm -f "$IDLE_COUNT"
    return 0
  fi
  mkdir -p "$IDLE_STATE"
  count="$(cat "$IDLE_COUNT" 2> /dev/null)"
  [[ "$count" =~ ^[0-9]+$ ]] || count=0
  count=$((count + 1))
  if [ "$count" -lt "$RANCHER_IDLE_CHECKS" ]; then
    echo "$count" > "$IDLE_COUNT"
    return 0
  fi
  # One more reading right before the stop, as a job may have started since the last one.
  if [ "$(rancher_state)" != idle ]; then
    rm -f "$IDLE_COUNT"
    return 0
  fi
  rm -f "$IDLE_COUNT"
  if "$RD_BIN/rdctl" shutdown > /dev/null 2>&1; then
    log "stopped Rancher Desktop (rdctl shutdown): idle for $RANCHER_IDLE_CHECKS checks in a row"
  else
    log "rdctl shutdown failed"
  fi
}

sweep_window
sweep_rancher
exit 0
