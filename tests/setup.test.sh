#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016,SC2034 # pass/fail helpers never fail; stand-ins are single-quoted on purpose
# Intent (the captain): one command, ./setup.sh, runs every stage in order,
# stops where something fails, and picks up there when run again. Intent (a
# filed defect, issue #27): after a git pull changed machine/, bash setup.sh
# skipped the done machine stage, so a Mac set up before gh-axi never got it.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
export HOME="$T/home" HR_NAME=builder HR_PASSWORD="sentinel-password-9f3" LOG="$T/log" LOGPW="$T/logpw" # a fixture password, never a real one
mkdir -p "$HOME" "$T/bin"
# A Mac's answer to uname, so the Apple silicon check passes on this computer.
printf '#!/bin/sh\n[ "$1" = -m ] && echo arm64 || echo Darwin\n' > "$T/bin/uname"; chmod +x "$T/bin/uname"
export PATH="$T/bin:$PATH"

# The repository's scripts with each stage replaced by one that records itself.
mkdir -p "$T/r/machines" "$T/r/keys"; (cd "$ROOT" && tar -cf - setup.sh pins.env lib stages machine) | tar -xf - -C "$T/r"
for s in account retire-no-mistakes machine claude-code cargo-path skills xcode runner-up github dod projects idle-sweep restart; do
  printf '#!/bin/sh\necho %s >> "$LOG"\n[ -z "${HR_PASSWORD-}" ] || echo %s >> "$LOGPW"\n[ "${STUB_FAIL-}" = %s ] && exit 1\n' "$s" "$s" "$s" > "$T/r/stages/$s.sh"
done
# The machine stand-in takes machine/ the way the real stage does, through the
# real lib/config.sh (with this user's own key, as the account stage leaves it).
mkdir -p "$HOME/.ssh"; make_key "$HOME/.ssh/id_ed25519"
printf '. "$(dirname "$0")/../lib/common.sh"; . "$HR_ROOT/lib/config.sh"\nensure_machine_file > /dev/null; take_machine\n' >> "$T/r/stages/machine.sh"
for s in account retire-no-mistakes machine claude-code cargo-path skills xcode runner-up github dod projects idle-sweep restart; do echo 'exit 0' >> "$T/r/stages/$s.sh"; done
run() { : > "$LOG"; : > "$LOGPW"; "$T/r/setup.sh" "$@" 2>&1; }
# old_mac [STAGE]: a Mac an earlier setup.sh set up, before STAGE existed when
# one is named. Every other stage is done, and its markers are empty files, as
# that setup.sh wrote them.
old_mac() {
  rm -rf "$HOME/.headless-runner"; run > /dev/null
  for s in account retire-no-mistakes machine claude-code cargo-path skills xcode runner-up github dod projects idle-sweep restart; do : > "$HOME/.headless-runner/done/$s"; done
  [ -z "${1-}" ] || rm "$HOME/.headless-runner/done/$1"
}

out="$(run)"; assert_eq "$(tr '\n' ' ' < "$LOG")" "account retire-no-mistakes machine claude-code cargo-path skills xcode runner-up github dod projects idle-sweep restart " "stages run in order"
assert_not_contains "$out" "$HR_PASSWORD" "the password is never printed"
assert_eq "$(tr '\n' ' ' < "$LOGPW")" "account machine xcode restart " "only the stages that use the password receive it"
run > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "restart " "a second run skips every finished stage"

rm -rf "$HOME/.headless-runner"
STUB_FAIL=xcode run > /dev/null && fail "a failing stage stops the run" || pass "a failing stage stops the run"
assert_eq "$(tr '\n' ' ' < "$LOG")" "account retire-no-mistakes machine claude-code cargo-path skills xcode " "nothing runs after the failure"
run > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "xcode runner-up github dod projects idle-sweep restart " "a rerun resumes at the failed stage"

rm -rf "$HOME/.headless-runner"
run --no-restart > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "account retire-no-mistakes machine claude-code cargo-path skills xcode runner-up github dod projects idle-sweep " "--no-restart leaves the restart out"
run xcode > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "xcode " "naming a stage runs only it, again"
run nonsense > /dev/null && fail "an unknown stage is refused" || pass "an unknown stage is refused"

# Intent (the captain's standing direction that no-mistakes is never used): a
# Mac set up before the retire-no-mistakes stage existed gets it with one more
# run, and nothing else.
old_mac retire-no-mistakes
run > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "retire-no-mistakes " "a Mac set up before the retire-no-mistakes stage gets only that stage on its next run"

# Intent (the captain): a Mac set up before the claude-code stage existed gets
# it with one more run after a git pull. Its other stages are done, so only the
# new one runs.
old_mac claude-code
run > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "claude-code " "a Mac set up before the claude-code stage gets only that stage on its next run"

# Intent (the captain: fix both Macs, whose pushing shells find cargo): a Mac
# set up before the cargo-path stage existed gets it with one more run.
old_mac cargo-path
run > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "cargo-path " "a Mac set up before the cargo-path stage gets only that stage on its next run"

# Intent (the captain's filed task: a skills stage): a Mac set up before it
# existed gets it with one more run, and nothing else.
old_mac skills
run > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "skills " "a Mac set up before the skills stage gets only that stage on its next run"

# Intent (the captain): a Mac set up before the github stage existed gets it
# with one more run, and nothing else.
old_mac github
run > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "github " "a Mac set up before the github stage gets only that stage on its next run"

# Intent (filed task: roj's dod tools on a work Mac): a Mac set up before the
# dod stage existed gets it with one more run, and nothing else.
old_mac dod
run > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "dod " "a Mac set up before the dod stage gets only that stage on its next run"

# Intent (the captain): a Mac set up before the idle-sweep stage existed
# gets it with one more run, after projects, and nothing else.
old_mac idle-sweep
run > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "idle-sweep " "a Mac set up before the idle-sweep stage gets only that stage on its next run"

# --- issue #27: machine/ before and after the change that added gh-axi to it
cp -r "$T/r/machine" "$T/pulled"
before_gh_axi() { rm "$1/gh-axi.nix"; grep -v gh-axi "$T/pulled/machine.nix" > "$1/machine.nix"; grep -v gh-axi "$T/pulled/flake.nix" > "$1/flake.nix"; }
pull() { cp "$T/pulled/"* "$1/"; }
CHANGED="flake.nix, gh-axi.nix, machine.nix"

# The Mac ran the machine stage from this checkout; a git pull here then brought gh-axi.
rm -rf "$HOME/.headless-runner"; before_gh_axi "$T/r/machine"
run > /dev/null; pull "$T/r/machine"
out="$(run)"; assert_eq "$(tr '\n' ' ' < "$LOG")" "machine restart " "after a git pull changes machine/, bash setup.sh runs the done machine stage again"
assert_contains "$out" "machine/ changed since the machine stage last ran ($CHANGED); running it again" "and says which files changed"
run > /dev/null; assert_eq "$(tr '\n' ' ' < "$LOG")" "restart " "the run after that skips the machine stage again"

# The Mac's markers predate markers naming their checkout, as on a Mac set up
# before this check: the run cannot tell which copy is newer, so it stops and
# says what to run, before asking for the password.
before_gh_axi "$T/r/machine"; old_mac; pull "$T/r/machine"
assert_contains "$("$T/r/setup.sh" --list)" "redo   machine (machine/ here differs from what it applied: $CHANGED)" "--list shows the machine stage as redo, not done"
: > "$LOG"; out="$(env -u HR_PASSWORD "$T/r/setup.sh" < /dev/null 2>&1)" && fail "a changed machine/ from an unknown checkout stops the run" || pass "a changed machine/ from an unknown checkout stops the run"
assert_contains "$out" "machine/ here differs from what the machine stage last applied on this Mac ($CHANGED). Run bash setup.sh machine to apply it" "and says which files differ and what to run"
assert_not_contains "$out" "no password" "before the password is asked"
assert_eq "$(cat "$LOG")" "" "and no stage runs"
[ -f "$HOME/.headless-runner/done/machine" ] && pass "and the machine stage stays marked done" || fail "the stop removed the machine stage's marker"

# The machine stage last ran from the pulled clone; the first download, still
# without gh-axi, is run again. It stops and names the copy the stage ran from.
rm -rf "$HOME/.headless-runner" "$T/download"; cp -r "$T/r" "$T/download"; before_gh_axi "$T/download/machine"
run > /dev/null
: > "$LOG"; out="$("$T/download/setup.sh" 2>&1)" && fail "a changed machine/ in another copy stops the run" || pass "a changed machine/ in another copy stops the run"
assert_contains "$out" "and that run was from another copy: $T/r. Run bash setup.sh machine to apply this copy's machine/" "and names the copy the machine stage last ran from"
assert_eq "$(cat "$LOG")" "" "and no stage runs"

# Intent (a filed defect, and rule R4 in VISION.md): a failed bash setup.sh
# machine took the marker away, and a plain run from an older copy then applied
# its older machine/. proofs/cases/R4.sh owns which runs stop, in any order of
# runs; this owns that the stop still names the copy.
STUB_FAIL=machine run machine > /dev/null && fail "the machine stage fails when named" || pass "the machine stage fails when named"
out="$("$T/download/setup.sh" 2>&1)" && fail "an older copy stops after a failed machine stage" || pass "an older copy stops after a failed machine stage"
assert_contains "$out" "and that run was from another copy: $T/r." "and names the copy the Mac has its machine/ from"
done_tests
