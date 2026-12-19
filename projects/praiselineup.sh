#!/usr/bin/env bash
# PraiseLineup: give its nightly its own Infisical login, clone it, its backend
# and the dotfiles in the standard place, make the gate simulator and try the
# checks. It never runs no-mistakes.
# A clone already there is brought up to date with GitHub first (a clean main,
# fast-forward only), so a rerun tries the checks and scripts of GitHub's main.
# shellcheck source=lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
# shellcheck source=lib/clone.sh
. "$HR_ROOT/lib/clone.sh"
# shellcheck source=lib/infisical.sh
. "$HR_ROOT/lib/infisical.sh"

# The nightly's release archive stage writes the app's ids from Infisical with
# this login. It is the stage's one step that may need a person, so it comes
# before the hours of checks.
ensure_nightly_login

PL="$(clone_latest rojcarranza/praiselineup)"
clone_latest rojcarranza/praiselineup-backend > /dev/null
clone_latest rojcarranza/dotfiles > /dev/null

export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
cd "$PL"
sh ios/Tools/make_gate_simulator.sh
sh ios/Tools/gate_unit_tests.sh

# Trial nightly: the real one, into a scratch results folder so the real one is
# untouched, and --no-post so no issue or notification is written. A full run
# takes up to six hours; it writes latest/result only when every stage ran.
scratch="$(mktemp -d)"
link_nightly_login "$scratch"
PL_NIGHTLY_HOME="$scratch" sh ios/Tools/nightly_ui_tests.sh --no-post
grep -q '^passed ' "$scratch/latest/result" \
  || die "the trial nightly did not write 'passed <commit>' in $scratch/latest/result"
rm -rf "$scratch"
say "trial nightly passed"
