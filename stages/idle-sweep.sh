#!/usr/bin/env bash
# Stage idle-sweep: a launch agent runs idle-sweep.sh from this repository's
# clone every 10 minutes. It closes an Infinitary window nobody uses and stops
# Rancher Desktop's VM after 30 idle minutes. Needs no password.
# shellcheck source=lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
require_apple_silicon_mac
# The agent runs the clone's copy, so a git pull there updates it.
SWEEP="$DEV_HOME/rojcarranza/headless-runner/idle-sweep.sh"
[ -f "$SWEEP" ] || die "$SWEEP is missing; run bash setup.sh runner-up first, then git pull in that clone"

PLIST="$HOME/Library/LaunchAgents/com.headless-runner.idle-sweep.plist"
mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
sed -e "s|@SWEEP@|$SWEEP|g" -e "s|@HOME@|$HOME|g" \
  "$HR_ROOT/launchd/com.headless-runner.idle-sweep.plist.tmpl" > "$PLIST"
launchctl bootout "gui/$(id -u)" "$PLIST" 2> /dev/null || true
launchctl bootstrap "gui/$(id -u)" "$PLIST"
launchctl print "gui/$(id -u)/com.headless-runner.idle-sweep" > /dev/null || die "the idle-sweep agent is not loaded"
say "idle-sweep agent loaded; running the first sweep"
bash "$SWEEP" >> "$HOME/Library/Logs/headless-runner-idle-sweep.log" 2>&1
