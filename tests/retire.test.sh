#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016,SC2034 # pass/fail helpers never fail; stand-ins are single-quoted on purpose
# Intent (the captain's standing direction that no-mistakes is never used, and
# the goal to clean up computers already set up by it): the retire-no-mistakes
# stage stops the daemon and removes its launch agent, the no-mistakes remote
# in the clones, the gate-guard hooks and the review-gate link.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
export HOME="$T/home" HR_NAME=builder DEV_HOME="$T/home/Dev/github.com" HR_STATE="$T/state" LOG="$T/log"
mkdir -p "$HOME" "$T/bin"
stub() { printf '#!/bin/sh\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
stub uname '[ "$1" = -m ] && echo arm64 || echo Darwin'
stub launchctl 'echo "launchctl $*" >> "$LOG"'
stub no-mistakes 'echo "no-mistakes $*" >> "$LOG"'
stub pkill 'echo "pkill $*" >> "$LOG"'

# A Mac an earlier setup left as it is: a gate repository with the gate-guard
# hooks the PraiseLineup script copied in, the review-gate link into the
# dotfiles clone, a clone whose no-mistakes remote is that gate, another clone
# whose remote of that name is not the tool's, and the daemon's launch agent.
old_mac() {
  rm -rf "$HOME"; : > "$LOG"
  mkdir -p "$HOME/.no-mistakes/repos/pl.git/hooks" "$DEV_HOME/rojcarranza/dotfiles/home/no-mistakes/review-gate" "$HOME/Library/LaunchAgents"
  for h in post-receive pre-receive pre-push pre-commit reference-transaction pre-receive.no-mistakes-user; do echo '#!/bin/sh' > "$HOME/.no-mistakes/repos/pl.git/hooks/$h"; done
  ln -s "$DEV_HOME/rojcarranza/dotfiles/home/no-mistakes/review-gate" "$HOME/.no-mistakes/review-gate"
  git init -q "$DEV_HOME/rojcarranza/praiselineup"
  git -C "$DEV_HOME/rojcarranza/praiselineup" remote add origin https://github.com/rojcarranza/praiselineup.git
  git -C "$DEV_HOME/rojcarranza/praiselineup" remote add no-mistakes "$HOME/.no-mistakes/repos/pl.git"
  git init -q "$DEV_HOME/someone/other"
  git -C "$DEV_HOME/someone/other" remote add no-mistakes https://example.com/someone/other.git
  : > "$HOME/Library/LaunchAgents/com.kunchenguid.no-mistakes.daemon.4f3a9c1e.plist"
  mkdir -p "$HOME/.claude/skills/no-mistakes" "$HOME/.agents/skills"
  ln -s "$HOME/.claude/skills/no-mistakes" "$HOME/.agents/skills/no-mistakes"
}
remotes() { git -C "$DEV_HOME/$1" remote | tr '\n' ' '; }

old_mac
bash "$ROOT/stages/retire-no-mistakes.sh" > "$T/out" 2>&1; rc=$?
assert_eq "$rc" 0 "the stage finishes on a Mac set up with no-mistakes"
assert_contains "$(cat "$LOG")" "no-mistakes daemon stop" "the running daemon is stopped through its own command"
assert_contains "$(cat "$LOG")" "no-mistakes daemon stop --force" "and with --force, which it needs while a pipeline run waits"
assert_contains "$(cat "$LOG")" "no-mistakes daemon uninstall --force" "its agent is uninstalled the same way"
assert_contains "$(cat "$LOG")" "-x no-mistakes" "a daemon left running is stopped by name"
[ ! -e "$HOME/.claude/skills/no-mistakes" ] && [ ! -L "$HOME/.agents/skills/no-mistakes" ] && pass "the /no-mistakes agent skill is gone from both folders" || fail "the agent skill is still there"
assert_contains "$(cat "$LOG")" "launchctl bootout gui/" "its launch agent is unloaded"
[ ! -e "$HOME/Library/LaunchAgents/com.kunchenguid.no-mistakes.daemon.4f3a9c1e.plist" ] && pass "its launch agent file is gone" || fail "its launch agent file is still there"
assert_eq "$(remotes rojcarranza/praiselineup)" "origin " "the PraiseLineup clone keeps origin and loses the no-mistakes remote"
assert_eq "$(remotes someone/other)" "no-mistakes " "a remote of that name that is not the tool's gate stays"
[ ! -e "$HOME/.no-mistakes" ] && [ ! -L "$HOME/.no-mistakes/review-gate" ] && pass "the gate folder, its gate-guard hooks and the review-gate link are gone" || fail "something of ~/.no-mistakes is left"
[ -d "$DEV_HOME/rojcarranza/dotfiles/home/no-mistakes/review-gate" ] && pass "what the review-gate link pointed at is not touched" || fail "the dotfiles' review-gate folder was removed"

# A rerun on the cleaned Mac changes nothing and succeeds.
: > "$LOG"
bash "$ROOT/stages/retire-no-mistakes.sh" > "$T/out" 2>&1; rc=$?
assert_eq "$rc" 0 "a rerun on a cleaned Mac finishes"
assert_eq "$(remotes rojcarranza/praiselineup)" "origin " "and leaves the clone as it was"

# The program is already gone (the machine stage ran first) but its agent file is not.
old_mac; rm "$T/bin/no-mistakes"
bash "$ROOT/stages/retire-no-mistakes.sh" > "$T/out" 2>&1; rc=$?
assert_eq "$rc" 0 "the stage finishes when the no-mistakes command is already gone"
[ ! -e "$HOME/Library/LaunchAgents/com.kunchenguid.no-mistakes.daemon.4f3a9c1e.plist" ] && [ ! -e "$HOME/.no-mistakes" ] && pass "and still removes the launch agent and the folder" || fail "something is left when the command is gone"
assert_contains "$(cat "$LOG")" "-x no-mistakes" "and stops a daemon by name"
done_tests
