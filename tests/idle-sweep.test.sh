#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016,SC2034 # pass/fail helpers never fail; stand-ins are single-quoted on purpose
# Intent (the captain): idle-sweep.sh closes an Infinitary window nobody
# uses and stops Rancher Desktop's VM after 30 idle minutes, and never stops
# the work (work run, work connect that share the app's identity) or a VM that
# is in use. Databases left by killed runs do not keep the VM up and are never
# touched. Stand-ins print what macOS, Docker and rdctl print; the process
# list is the real one from the Air on 11 December 2026.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
export HOME="$T/home" HR_NAME=builder HR_STATE="$T/state" HR_TOOL_PATH="$T/bin" HR_KILL="$T/bin/kill"
RD="$HOME/.rd/bin"
mkdir -p "$RD" "$T/fixture"
APP="/Users/builder/Library/Application Support/infinitary/work/app/Infinitary.app/Contents/MacOS/Infinitary"
RANCHER="/Applications/Rancher Desktop.app/Contents/MacOS/Rancher Desktop"
PROCS="$T/fixture/procs" # one process per line: pid, tab, executable, tab, arguments
stub() { printf '#!/bin/sh\n%s\n' "$2" > "$1"; chmod +x "$1"; }

# pgrep -u UID -f PATTERN: the pids whose arguments match; ps -p PID -o comm=|args=.
stub "$T/bin/pgrep" 'pat=""; while [ $# -gt 0 ]; do case "$1" in -u) shift ;; -f) ;; *) pat="$1" ;; esac; shift; done
awk -F"\t" -v p="$pat" "BEGIN{r=0} \$3 ~ p {print \$1; r=1} END{exit !r}" "'"$PROCS"'" | head -n 50 | { read -r first || exit 1; echo "$first"; cat; }'
stub "$T/bin/ps" 'pid=""; col=""; while [ $# -gt 0 ]; do case "$1" in -p) pid="$2"; shift ;; -o) col="$2"; shift ;; esac; shift; done
case "$col" in comm=) awk -F"\t" -v p="$pid" "\$1==p {print \$2}" "'"$PROCS"'" ;; args=) awk -F"\t" -v p="$pid" "\$1==p {print \$3}" "'"$PROCS"'" ;; esac'
stub "$T/bin/stat" 'cat "'"$T"'/fixture/console"'
stub "$T/bin/ioreg" '[ -f "'"$T"'/fixture/idle" ] || exit 0
printf "    | |   \"HIDIdleTime\" = %s\n" "$(( $(cat "'"$T"'/fixture/idle") * 1000000000 ))"'
stub "$T/bin/kill" 'echo "$*" >> "'"$T"'/fixture/kill-log"'
stub "$T/bin/date" 'echo "2026-12-11 23:40:00"'
for never in osascript killall open pkill; do stub "$T/bin/$never" 'echo "$0 $*" >> "'"$T"'/fixture/never-log"'; done
default_docker() {
  stub "$RD/docker" 'echo "$*" >> "'"$T"'/fixture/docker-log"
  case "$1" in
    info) [ ! -f "'"$T"'/fixture/docker-down" ] || exit 1; echo "Server Version: 28.0.0" ;;
    ps) cat "'"$T"'/fixture/containers" ;;
    exec) case "$*" in *pg_stat_activity*) cat "'"$T"'/fixture/clients" ;; *) echo "unexpected: $*" >&2; exit 1 ;; esac ;;
  esac'
}
stub "$RD/rdctl" 'echo "$*" >> "'"$T"'/fixture/rdctl-log"'

# A Mac as the Air was on 11 December 2026: the window, the work's two processes,
# a shell looking at the window's path, Rancher with its test Postgres.
reset() {
  default_docker
  rm -rf "$HR_STATE" "$T/fixture"/*-log "$T/fixture/docker-down"
  printf '%s\t%s\t%s\n' \
    4831 "$APP" "$APP" \
    13009 "$APP" "$APP work run" \
    48892 "$APP" "$APP work connect --from-home --home Q3mZ8vKd1RtLx0aBnW5yHcE7sUfJ2oPg --device 7c1e9a40-5b3d-4f26-8a17-d0e4b6f93c25" \
    50001 /usr/bin/tail "/usr/bin/tail -f $APP" \
    96705 "$RANCHER" "$RANCHER" > "$PROCS"
  echo builder > "$T/fixture/console"; echo 4000 > "$T/fixture/idle"
  echo praiselineup-test-pg > "$T/fixture/containers"; echo 0 > "$T/fixture/clients"
}
sweep() { "$ROOT/idle-sweep.sh" 2>&1; }
killed() { cat "$T/fixture/kill-log" 2> /dev/null | tr '\n' ' '; }
shutdowns() { cat "$T/fixture/rdctl-log" 2> /dev/null | tr '\n' ' '; }

# --- the window
reset; echo 600 > "$T/fixture/idle"
out="$(sweep)"; assert_eq "$(killed)" "" "the account at the screen using the Mac keeps its window"
reset; echo 3599 > "$T/fixture/idle"; sweep > /dev/null
assert_eq "$(killed)" "" "59 minutes without input keeps the window"
reset; echo 3600 > "$T/fixture/idle"; out="$(sweep)"
assert_eq "$(killed)" "-TERM 4831 " "60 minutes without input closes the window with SIGTERM on its pid"
assert_contains "$out" "closed the Infinitary window (pid 4831, SIGTERM): no keyboard or mouse input for 60 minutes" "and logs one line saying why"
reset; echo guest > "$T/fixture/console"; echo 5 > "$T/fixture/idle"; out="$(sweep)"
assert_eq "$(killed)" "-TERM 4831 " "another account at the screen closes the window, input or not"
assert_contains "$out" "guest is at the screen, not builder" "and the line names who is at the screen"
assert_not_contains "$out" "13009" "the work's processes are not in the log"
assert_not_contains "$(killed)" "13009" "work run is never stopped"
assert_not_contains "$(killed)" "48892" "work connect is never stopped"
assert_not_contains "$(killed)" "50001" "nor a process that only has the window's path in its arguments"
assert_eq "$(cat "$T/fixture/never-log" 2> /dev/null)" "" "no quit by app name: osascript, killall, open and pkill are never run"
reset; echo > "$T/fixture/console"; sweep > /dev/null
assert_eq "$(killed)" "" "an unreadable screen owner closes nothing"
reset; rm "$T/fixture/idle"; sweep > /dev/null
assert_eq "$(killed)" "" "an unreadable input time closes nothing"
reset; printf '%s\t%s\t%s\n' 13009 "$APP" "$APP work run" 48892 "$APP" "$APP work connect" > "$PROCS"; echo guest > "$T/fixture/console"; sweep > /dev/null
assert_eq "$(killed)" "" "with only the work running, there is no window and nothing is stopped"
reset; printf '%s\t%s\t%s\n' 7 "$APP" "$APP mcp serve" > "$PROCS"; echo guest > "$T/fixture/console"; sweep > /dev/null
assert_eq "$(killed)" "" "a process with a subcommand this script does not know is left alone"

# --- Rancher Desktop
# Three idle checks in a row, then one more reading, stop it; ten minutes apart.
reset; echo 600 > "$T/fixture/idle"
sweep > /dev/null; sweep > /dev/null
assert_eq "$(shutdowns)" "" "two idle checks do not stop Rancher"
out="$(sweep)"
assert_eq "$(shutdowns)" "shutdown " "the third idle check in a row runs rdctl shutdown"
assert_contains "$out" "stopped Rancher Desktop (rdctl shutdown)" "and logs one line"
sweep > /dev/null; assert_eq "$(shutdowns)" "shutdown " "the count starts again after a stop"
assert_not_contains "$(cat "$T/fixture/docker-log")" "dropdb" "no database is dropped"
assert_not_contains "$(cat "$T/fixture/docker-log")" "createdb" "nor made"

# A used VM is never stopped.
reset; echo 600 > "$T/fixture/idle"; printf 'praiselineup-test-pg\nbuild-cache\n' > "$T/fixture/containers"
for _ in 1 2 3 4; do sweep > /dev/null; done
assert_eq "$(shutdowns)" "" "a container other than the test Postgres keeps the VM up"
reset; echo 600 > "$T/fixture/idle"; echo 1 > "$T/fixture/clients"
for _ in 1 2 3 4; do sweep > /dev/null; done
assert_eq "$(shutdowns)" "" "a client connected to the test Postgres keeps the VM up"
for script in with_local_server.sh run-tests.sh test-db.sh; do
  reset; echo 600 > "$T/fixture/idle"; printf '60001\t/bin/sh\tsh ios/Tools/%s true\n' "$script" >> "$PROCS"
  for _ in 1 2 3 4; do sweep > /dev/null; done
  assert_eq "$(shutdowns)" "" "a running $script keeps the VM up"
done
# A use that ends restarts the count: two idle checks, then a client, then two more.
reset; echo 600 > "$T/fixture/idle"; sweep > /dev/null; sweep > /dev/null
echo 2 > "$T/fixture/clients"; sweep > /dev/null; echo 0 > "$T/fixture/clients"; sweep > /dev/null; sweep > /dev/null
assert_eq "$(shutdowns)" "" "a busy check in between restarts the count"
sweep > /dev/null; assert_eq "$(shutdowns)" "shutdown " "three idle checks in a row after it stop the VM"
# The re-check before the stop: a job started since the last reading.
reset; echo 600 > "$T/fixture/idle"; sweep > /dev/null; sweep > /dev/null
stub "$RD/docker" 'echo "$*" >> "'"$T"'/fixture/docker-log"
case "$1" in info) echo ok ;; ps) cat "'"$T"'/fixture/containers" ;; exec) n="$(cat "'"$T"'/fixture/calls" 2> /dev/null || echo 0)"; echo $((n + 1)) > "'"$T"'/fixture/calls"; [ "$n" -ge 1 ] && echo 1 || echo 0 ;; esac'
rm -f "$T/fixture/calls"; sweep > /dev/null
assert_eq "$(shutdowns)" "" "a client that appears at the re-check keeps the VM up"
assert_eq "$(ls "$HR_STATE/idle-sweep" 2> /dev/null)" "" "and starts the count again"

# Leftover databases from killed runs do not keep it up and are never read or touched.
reset; echo 600 > "$T/fixture/idle"
stub "$RD/docker" 'echo "$*" >> "'"$T"'/fixture/docker-log"
case "$1" in
  info) echo ok ;;
  ps) echo praiselineup-test-pg ;;
  exec) case "$*" in *pg_stat_activity*) echo 0 ;; *) echo "pl_live_93619_1 pl_test_90609 pl_test_92522"; exit 1 ;; esac ;;
esac'
sweep > /dev/null; sweep > /dev/null; sweep > /dev/null
assert_eq "$(shutdowns)" "shutdown " "three leftover databases do not keep the VM up"
assert_eq "$(grep -c 'exec' "$T/fixture/docker-log")" 4 "only the client count is read from Postgres: one reading per check, plus the re-check"
assert_not_contains "$(grep exec "$T/fixture/docker-log")" "dropdb" "and no database is dropped"

# Rancher not running, or Docker not answering: nothing to do.
reset; echo 600 > "$T/fixture/idle"; printf '%s\t%s\t%s\n' 4831 "$APP" "$APP" > "$PROCS"
sweep > /dev/null; sweep > /dev/null; sweep > /dev/null
assert_eq "$(cat "$T/fixture/docker-log" 2> /dev/null)" "" "no Rancher process: Docker is not asked and nothing is stopped"
assert_eq "$(shutdowns)" "" "and rdctl is not run"
reset; echo 600 > "$T/fixture/idle"; touch "$T/fixture/docker-down"
sweep > /dev/null; sweep > /dev/null; sweep > /dev/null
assert_eq "$(shutdowns)" "" "Docker not answering leaves Rancher as it is"

# --- the stage: installs the agent every 600 seconds from the clone, then sweeps once
export DEV_HOME="$T/dev"
CLONE="$DEV_HOME/rojcarranza/headless-runner"; mkdir -p "$CLONE" "$HOME/Library/Logs"
stub "$T/bin/uname" '[ "$1" = -m ] && echo arm64 || echo Darwin'
stub "$T/bin/launchctl" 'echo "$*" >> "'"$T"'/fixture/launchctl-log"'
printf '#!/bin/sh\necho swept >> "%s"\n' "$T/fixture/swept" > "$CLONE/idle-sweep.sh"
env -u HR_PASSWORD bash "$ROOT/stages/idle-sweep.sh" > /dev/null 2>&1 && pass "the stage needs no password" || fail "the stage needs no password"
PLIST="$HOME/Library/LaunchAgents/com.headless-runner.idle-sweep.plist"
assert_contains "$(cat "$PLIST")" "<key>StartInterval</key><integer>600</integer>" "the agent runs every 600 seconds"
assert_contains "$(cat "$PLIST")" "<string>$CLONE/idle-sweep.sh</string>" "the agent runs the clone's idle-sweep.sh"
assert_not_contains "$(cat "$PLIST")" "@" "no placeholder is left in the agent"
LC="$(cat "$T/fixture/launchctl-log")"
assert_eq "$(grep -n "^bootout gui/" <<< "$LC" | cut -d: -f1)" 1 "the stage first boots out the agent a rerun leaves loaded"
assert_eq "$(grep -n "^bootstrap gui/" <<< "$LC" | cut -d: -f1)" 2 "and only then bootstraps it"
assert_eq "$(cat "$T/fixture/swept")" "swept" "and the stage runs the sweep once"
rm "$CLONE/idle-sweep.sh" "$PLIST"
bash "$ROOT/stages/idle-sweep.sh" > /dev/null 2>&1 && fail "a Mac without the clone's idle-sweep.sh stops the stage" || pass "a Mac without the clone's idle-sweep.sh stops the stage"
[ ! -e "$PLIST" ] && pass "and installs no agent" || fail "and installs no agent"
done_tests
