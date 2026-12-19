#!/usr/bin/env bash
# Stage retire-no-mistakes: removes what earlier runs of this setup left of
# no-mistakes, which the captain no longer uses in any project: its daemon and
# launch agent, the "no-mistakes" remote in every clone, and ~/.no-mistakes (the
# gate repositories, their gate-guard hooks and the review-gate link). A Mac
# set up before this stage existed gets it with one more run. It comes before
# the machine stage so the no-mistakes command still exists when the daemon is
# stopped through it; the machine stage then drops the program itself.
# Needs no password. A rerun finds nothing left and changes nothing.
# shellcheck source=lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
require_apple_silicon_mac

NM_HOME="$HOME/.no-mistakes"

# The daemon first: it holds the gate repositories open and its launch agent
# would start it again. The command stops it and removes its own agent.
if command -v no-mistakes > /dev/null 2>&1; then
  no-mistakes daemon stop > /dev/null 2>&1 || true
  no-mistakes daemon uninstall > /dev/null 2>&1 || true
fi
# The program may already be gone while its launch agent is not; a plist left
# in place would keep starting a daemon whose program is missing.
for plist in "$HOME"/Library/LaunchAgents/com.kunchenguid.no-mistakes*.plist; do
  [ -e "$plist" ] || continue
  launchctl bootout "gui/$(id -u)" "$plist" > /dev/null 2>&1 || true
  rm -f "$plist"
  say "removed the no-mistakes launch agent $(basename "$plist")"
done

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

# Its folder holds the gate repositories and the hooks installed in them. The
# review-gate link points into the dotfiles clone, which stays; rm without -r
# on a link removes the link alone.
if [ -d "$NM_HOME" ] && [ ! -L "$NM_HOME" ]; then
  rm -f "$NM_HOME/review-gate"
  rm -rf "$NM_HOME"
  say "removed $NM_HOME"
fi
