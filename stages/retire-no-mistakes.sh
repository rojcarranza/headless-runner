#!/usr/bin/env bash
# Stage retire-no-mistakes: removes what earlier runs of this setup left of
# no-mistakes, which the captain no longer uses in any project: its daemon and
# launch agent, the "no-mistakes" remote in every clone, and ~/.no-mistakes (the
# gate repositories, their gate-guard hooks and the review-gate link), and the
# /no-mistakes agent skill its init installed for Claude Code and other agents. A Mac
# set up before this stage existed gets it with one more run. It comes before
# the machine stage so the no-mistakes command is usually still there to stop
# its daemon cleanly; when the machine stage already removed it, the process
# is stopped by name instead.
# Needs no password. A rerun finds nothing left and changes nothing.
# shellcheck source=lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
require_apple_silicon_mac

NM_HOME="$HOME/.no-mistakes"

# The daemon first: it holds the gate repositories open and its launch agent
# would start it again. The command stops it and removes its own agent; without
# --force both refuse while a pipeline run is pending or running, and such
# runs (abandoned at an approval gate) are what this stage ends.
if command -v no-mistakes > /dev/null 2>&1; then
  no-mistakes daemon stop --force > /dev/null 2>&1 || true
  no-mistakes daemon uninstall --force > /dev/null 2>&1 || true
fi
# The program may already be gone while its launch agent is not; a plist left
# in place would keep starting a daemon whose program is missing.
for plist in "$HOME"/Library/LaunchAgents/com.kunchenguid.no-mistakes*.plist; do
  [ -e "$plist" ] || continue
  launchctl bootout "gui/$(id -u)" "$plist" > /dev/null 2>&1 || true
  rm -f "$plist"
  say "removed the no-mistakes launch agent $(basename "$plist")"
done

# A daemon the command did not stop: one started detached when its launch agent
# failed, or any when the command is already gone. launchctl bootout above is
# asynchronous, so this also settles the race with the deletion below.
pkill -u "$(id -u)" -x no-mistakes > /dev/null 2>&1 || true

# The "no-mistakes" remote of every clone, where it points into ~/.no-mistakes
# (a remote of that name anywhere else is not the tool's and stays).
for dot_git in "$DEV_HOME"/*/*/.git; do
  [ -e "$dot_git" ] || continue
  clone="$(dirname "$dot_git")"
  url="$(git -C "$clone" config --get remote.no-mistakes.url 2> /dev/null)" || continue
  case "$url" in
    "$NM_HOME"/*)
      git -C "$clone" remote remove no-mistakes
      say "removed the no-mistakes remote from $clone" ;;
  esac
done

# Its folder holds the gate repositories (and any commit in them never pushed
# to GitHub) and the hooks installed in them. The review-gate link inside it
# points into the dotfiles clone, which stays: rm -rf removes the link alone.
if [ -d "$NM_HOME" ] && [ ! -L "$NM_HOME" ]; then
  rm -rf "$NM_HOME"
  say "removed $NM_HOME"
fi

# The agent skill, which tells agents to run no-mistakes. rm -rf on a link
# removes the link alone.
for skill in "$HOME/.claude/skills/no-mistakes" "$HOME/.agents/skills/no-mistakes"; do
  if [ -e "$skill" ] || [ -L "$skill" ]; then
    rm -rf "$skill"
    say "removed the no-mistakes agent skill $skill"
  fi
done
