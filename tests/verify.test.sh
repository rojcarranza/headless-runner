#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016,SC2034 # pass/fail helpers never fail; stand-ins are single-quoted on purpose
# Intent (the captain): verify.sh reads every setting back, reports one line
# per check, changes nothing, and also reports the case where another user is
# at the screen. Stand-ins print what macOS prints; FILEVAULT, LID, RESTING and PLACE_MACHINE break one
# check each, and CONSOLE sets which user is at the screen. Intent (the
# captain): verify.sh also checks claude --version in a non-interactive SSH command.
# Intent (the captain): a work computer runs chrome-devtools-axi by name in every
# shell, and it works there, which needs Google Chrome.
# Intent (the captain, filed task: lavish-axi on every work computer): a work
# computer runs lavish-axi by name in every shell.
# Intent (the captain): a work computer has Node.js with npx, so a project's
# gate can run its npx lint step there.
# Intent (a filed defect: PraiseLineup's nightly archive stage failed on a
# runner Mac with no Infisical sign-in; the captain chose a login of the
# nightly's own): verify.sh checks that login is kept as the archive stage reads
# it, mode 600, and that Infisical accepts it, with Infisical's reason when not.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
export HOME="$T/home" HR_NAME=builder DEV_HOME="$T/home/Dev/github.com"
export HR_STATE="$T/state"
mkdir -p "$HOME" "$DEV_HOME/rojcarranza/headless-runner/.git" "$T/bin"
echo 'export DEV_HOME="'"$DEV_HOME"'"' > "$HOME/.zprofile"

stub() { printf '#!/bin/sh\n%s\n' "$2" > "$T/bin/$1"; chmod +x "$T/bin/$1"; }
stub uname '[ "$1" = -m ] && echo arm64 || echo Darwin'
stub id 'case "$1" in -Gn) echo "staff admin everyone" ;; -u) echo 501 ;; *) echo builder ;; esac'
stub sysadminctl 'echo "2026-11-22 sysadminctl[1:2] Secure token is ENABLED for user builder" >&2'
stub nc 'exit 0'
stub pmset 'printf " SleepDisabled\t\t${LID-1}\n"'
stub xcodebuild 'case "$1" in -version) printf "Xcode 27.1\nBuild version 27A100\n" ;; esac'
stub xcrun 'case "$*" in "simctl list runtimes available") echo "iOS 27.1 (27.1 - 27A5000) - com.apple.CoreSimulator.SimRuntime.iOS-27-1" ;; "simctl list devices available") printf "== Devices ==\n-- iOS 27.1 --\n    iPhone 18 Pro (AAAAAAAA-0000-0000-0000-000000000001) (Shutdown)\n    iPad Pro 11-inch (M5) (AAAAAAAA-0000-0000-0000-000000000002) (Shutdown)\n" ;; esac'
stub git 'exit 0'; stub gh 'exit 0'
# gh-axi api /user reads gh's token from the login keychain, which macOS opens
# only to the signed-in session (launchd's jobs); anywhere else, as over SSH,
# it says what the real one says there. $T/signed-out: no sign-in anywhere.
stub gh-axi '[ -n "${IN_SIGNED_IN_SESSION-}" ] && [ ! -e "'"$T"'/signed-out" ] && { echo "login: octo"; exit 0; }
echo "error: \"gh: Requires authentication (HTTP 401)\""; echo "code: UNKNOWN"; exit 1'
stub python3 'exit 0'
stand_in_launchctl "$T/bin"
# The idle-sweep agent: AGENT=none is a Mac where launchd does not know it.
mv "$T/bin/launchctl" "$T/bin/launchctl-real"
stub launchctl 'case "$*" in *com.headless-runner.idle-sweep*) [ "${AGENT-loaded}" = loaded ] || exit 113 ;; *gui/*/baseline-refresh*) [ "${REFRESH-loaded}" = loaded ] || exit 113 ;; esac
exec "$(dirname "$0")/launchctl-real" "$@"'
# runner-up's real status lines; RESTING=1 rests the place and a job waits on the pool.
stub runner-up 'echo "place host-1 on ${PLACE_MACHINE-builder} (host, 4 cores, 8192 MB) $([ "${RESTING-}" = 1 ] && echo "resting (agent unreachable since 2026-11-22T10:00:00Z)" || echo free)"
echo "waiting rojcarranza/builder-app builder job-1 since 2026-11-22T10:00:00Z"'
stub pgrep 'case "$*" in *"-x no-mistakes"*) [ -n "${NM_RUNNING-}" ]; exit ;; esac
echo 123'
stub stat 'echo "${CONSOLE-builder}"'
stub osascript 'exit 0'
# headless's own verify.sh "DIR", as the pinned clone holds it; FILEVAULT=on breaks one line.
HV="$DEV_HOME/kunchenguid/headless/skills/headless/scripts/mac/verify.sh"
mkdir -p "$(dirname "$HV")" "$T/rancher" "$HOME/Library/LaunchAgents"
printf '#!/bin/sh\necho "ok    read with $1"\necho "ok    password sign-in refused (key only)"\nif [ "${FILEVAULT-off}" = on ]; then echo "FAIL  FileVault off (needed for automatic sign-in) (found true, want false)"; else echo "ok    FileVault off (needed for automatic sign-in)"; fi\n' > "$HV"
# The skill and command links as the skills stage leaves them (skills.test.sh
# runs that stage and owns what verify.sh says of them).
mkdir -p "$DEV_HOME/rojcarranza/skills/skills/new-project" "$DEV_HOME/rojcarranza/skills/commands" \
  "$HOME/.claude/skills" "$HOME/.claude/commands" "$HOME/.agents/skills"
: > "$DEV_HOME/rojcarranza/skills/commands/firstmate.md"
ln -s "$DEV_HOME/rojcarranza/skills/skills/new-project" "$HOME/.claude/skills/new-project"
ln -s "$DEV_HOME/rojcarranza/skills/skills/new-project" "$HOME/.agents/skills/new-project"
ln -s "$DEV_HOME/rojcarranza/skills/commands/firstmate.md" "$HOME/.claude/commands/firstmate.md"
export HR_RANCHER_APP="$T/rancher" HR_CHROME_APP="$T/chrome"
mkdir -p "$T/chrome"
# Claude Code as the claude-code stage leaves it, and SSH commands run as sshd runs them.
install_claude_native "$HOME" 2.1.357
# baseline as its install script leaves it, with a gate command.
install_baseline "$HOME"
# infisical and npx as Homebrew links them, printing what 0.45.15 and npm 11.6.2 print, and
# chrome-devtools-axi as the Nix system links it, printing what 0.1.46 prints.
# A shell's PATH comes from nix-darwin's /etc/zshenv, which lists the Nix
# system's folder first and Homebrew's folder last; the first ~/.zshenv line
# stands in for it, so this computer's own /etc/zshenv cannot decide the
# result, nor start the real tools a set-up Mac has. Every run keeps that line.
# write_zshenv 0: a Mac whose shells lack Homebrew's folder. write_zshenv 1 0:
# a Mac without the claude-code stage's line.
mkdir -p "$T/homebrew/bin" "$T/system/bin"
# The nightly's login, with a client id and secret shaped as Infisical makes
# them, made up for this test, and an Infisical that accepts only them.
ID=59aaeb64-a218-419c-abf7-1b2074bf15a6
SECRET=8076819dd5b3e955b348b274a98bff9e19a5027fc558965956b3d16d1f87709d # baseline:allow-secret: a fixture client secret, never a real one
stand_in_infisical "$T/homebrew/bin" "$ID" "$SECRET"
export HR_NIGHTLY_LOGIN="$HOME/Library/Application Support/PraiseLineup/nightly/infisical-identity"
mkdir -p "$(dirname "$HR_NIGHTLY_LOGIN")"
printf 'INFISICAL_UNIVERSAL_AUTH_CLIENT_ID=%s\nINFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET=%s\n' "$ID" "$SECRET" > "$HR_NIGHTLY_LOGIN"
chmod 600 "$HR_NIGHTLY_LOGIN"
# verify.sh's own PATH lists Homebrew's folder, as lib/common.sh's does on a Mac.
export HR_TOOL_PATH="$T/bin:$T/homebrew/bin"
printf '#!/bin/sh\necho "0.1.46"\n' > "$T/system/bin/chrome-devtools-axi"
printf '#!/bin/sh\necho "0.1.100"\n' > "$T/system/bin/lavish-axi"
printf '#!/bin/sh\necho "11.6.2"\n' > "$T/homebrew/bin/npx"
chmod +x "$T/homebrew/bin/npx" "$T/system/bin/chrome-devtools-axi" "$T/system/bin/lavish-axi"
write_zshenv() {
  if [ "${1-1}" = 1 ]; then echo "export PATH=$T/system/bin:/usr/bin:/bin:/usr/sbin:/sbin:$T/homebrew/bin"; else echo "export PATH=$T/system/bin:/usr/bin:/bin:/usr/sbin:/sbin"; fi > "$HOME/.zshenv"
  [ "${2-1}" = 0 ] || printf '%s\n' 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.zshenv"
}
write_zshenv
HR_ZSH="$(command -v zsh)"; export HR_ZSH
stand_in_ssh "$T/bin"
# GitHub answers git@github.com with its greeting (and exit 1) while the key is on the account (GH_KEY=none: refused).
mv "$T/bin/ssh" "$T/bin/ssh-host"
printf '#!/bin/sh\ncase "$*" in\n  *git@github.com*) [ "${GH_KEY-ok}" = ok ] && { echo "Hi octo! You'"'"'ve successfully authenticated, but GitHub does not provide shell access."; exit 1; }; echo "Permission denied (publickey)." >&2; exit 255 ;;\nesac\nexec "$(dirname "$0")/ssh-host" "$@"\n' > "$T/bin/ssh"; chmod +x "$T/bin/ssh"
# Tailscale's prefs as tailscale debug prefs prints them; SSH=on turns Tailscale SSH on.
stub tailscale 'printf "{\n\t\"ControlURL\": \"https://controlplane.tailscale.com\",\n\t\"RunSSH\": %s,\n\t\"WantRunning\": true\n}\n" "$([ "${SSH-off}" = on ] && echo true || echo false)"'
# sshd's keys as nix-darwin leaves them: the user's own file holds the Mac's own
# key (headless's first sign-in), the file nix-darwin serves holds sshKeys: the
# own key and the first mate computer's.
mkdir -p "$HOME/.ssh"; make_key "$HOME/.ssh/id_ed25519"; make_key "$T/mate"
cat "$HOME/.ssh/id_ed25519.pub" > "$HOME/.ssh/authorized_keys"
export NIX_AUTHORIZED_KEYS="$T/nix_authorized_keys"
cat "$HOME/.ssh/id_ed25519.pub" "$T/mate.pub" > "$NIX_AUTHORIZED_KEYS"
export PATH="$T/bin:$PATH"

out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 0 "a healthy Mac passes"
assert_contains "$out" "all checks passed" "the summary says so"
assert_contains "$out" "ok    FileVault off" "each check is one line, headless's own lines among them"
assert_contains "$out" "switched-user check skipped" "at the screen: the switched-user check says it is skipped"

assert_contains "$out" "ok    Tailscale SSH is off" "Tailscale SSH off passes"
assert_contains "$out" "ok    SSH authorizes a key other than" "a second key passes"

out="$(SSH=on "$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "Tailscale SSH on fails the run"
assert_contains "$out" "FAIL  Tailscale SSH is off" "and names the line"

cat "$HOME/.ssh/id_ed25519.pub" "$HOME/.ssh/id_ed25519.pub" > "$NIX_AUTHORIZED_KEYS"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "only the own key authorized fails the run"
assert_contains "$out" "FAIL  SSH authorizes a key other than" "and names the line"
rm "$NIX_AUTHORIZED_KEYS"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a missing nix-darwin key file leaves only the own key and fails the run"
cat "$HOME/.ssh/id_ed25519.pub" "$T/mate.pub" > "$NIX_AUTHORIZED_KEYS"

out="$(FILEVAULT=on "$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "FileVault on fails the run"
assert_contains "$out" "FAIL  FileVault off" "and names the line"

out="$(CONSOLE=guest "$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 0 "another user at the screen still passes"
assert_contains "$out" "ok    another user (guest) is at the screen" "and the switched-user check runs"
assert_contains "$out" "ok    work still runs here" "runner-up and the simulator answer in this session"
assert_contains "$(CONSOLE=builder "$ROOT/verify.sh" 2>&1)" "ok    read with $HR_STATE/config/builder" "headless's verify.sh is run on this computer's config folder, which checks password refusal"

out="$(RESTING=1 "$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a resting runner-up place fails the run, whatever waits on its pool"
assert_contains "$out" "FAIL  runner-up has a place on builder and it is not resting" "and names the line"
out="$(PLACE_MACHINE=other "$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "no runner-up place for this computer fails the run, a waiting line named for it does not pass it"

out="$(LID=0 "$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a Mac that sleeps when the lid closes fails the run"
assert_contains "$out" "FAIL  awake with the lid closed" "and names the line"

# claude found only by its full path is what stopped Infinitary from finding it.
write_zshenv 1 0
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "claude that SSH commands cannot run by name fails the run"
assert_contains "$out" "FAIL  claude runs by name in a non-interactive SSH command" "and names the line"
write_zshenv
mv "$HOME/.local" "$T/local"
assert_contains "$("$ROOT/verify.sh" 2>&1)" "FAIL  Claude Code is installed at ~/.local/bin/claude" "no Claude Code fails its line"
mv "$T/local" "$HOME/.local"
# Intent (filed task, issue #53): a Claude Code too old to list the newest
# models fails verify.sh. 2.1.331 is what such a Mac reported.
install_claude_native "$HOME" 2.1.331
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "an old Claude Code fails the run"
assert_contains "$out" "FAIL  Claude Code is 2.1.357 or later" "and names the line"
install_claude_native "$HOME" 2.1.357

# Intent (the captain's goal: baseline gate exists on the computer): a baseline
# whose usage lists no gate command fails its line, though it prints that usage
# and exits 0 for --help.
install_baseline "$HOME" nogate
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a Mac whose baseline lists no gate command fails the run"
assert_contains "$out" "FAIL  baseline lists its gate command in a non-interactive SSH command" "and names the line"
install_baseline "$HOME"

# Intent (the captain: fix both Macs): where Rust is in ~/.cargo/bin, cargo and
# cargo-clippy answer by name in a non-interactive SSH command.
assert_not_contains "$("$ROOT/verify.sh" 2>&1)" "cargo" "a Mac without Rust has no cargo line"
mkdir -p "$HOME/.cargo/bin"
for t in cargo cargo-clippy; do printf '#!/bin/sh\necho "%s 1.96.0"\n' "$t" > "$HOME/.cargo/bin/$t"; chmod +x "$HOME/.cargo/bin/$t"; done
printf '%s\n' 'export PATH="$HOME/.cargo/bin:$PATH"' >> "$HOME/.zshenv"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 0 "Rust on SSH commands' PATH passes"
assert_contains "$out" "ok    cargo runs by name in a non-interactive SSH command" "cargo has its line"
assert_contains "$out" "ok    cargo-clippy runs by name in a non-interactive SSH command" "and so does cargo-clippy"
printf 'export PATH=%s\n' "$T/system/bin:/usr/bin:/bin:$HOME/.local/bin:$T/homebrew/bin" >> "$HOME/.zshenv"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "Rust off SSH commands' PATH fails the run"
assert_contains "$out" "FAIL  cargo-clippy runs by name in a non-interactive SSH command" "and names the line"
rm -rf "$HOME/.cargo"; write_zshenv

# The switched-user check must fail when the coordinator is not running.
stub pgrep 'case "$*" in *"-x no-mistakes"*) [ -n "${NM_RUNNING-}" ]; exit ;; esac
exit 1'
out="$(CONSOLE=guest "$ROOT/verify.sh" 2>&1)"
assert_contains "$out" "FAIL  work still runs here" "with another user at the screen, a stopped runner-up fails the work-still-runs line"
stub pgrep 'case "$*" in *"-x no-mistakes"*) [ -n "${NM_RUNNING-}" ]; exit ;; esac
echo 123'

# After a restart the login agent must go: its file is deleted before the agent
# is stopped, because stopping the agent ends the script.
PLIST="$HOME/Library/LaunchAgents/com.headless-runner.verify.plist"
mv "$T/bin/launchctl" "$T/bin/launchctl-launchd"
stub launchctl "[ \"\$1 \$2\" = 'bootout gui/501/com.headless-runner.verify' ] && { [ -e '$PLIST' ] && echo file-still-there > '$T/order' || echo file-gone > '$T/order'; }
exec \"\$(dirname \"\$0\")/launchctl-launchd\" \"\$@\""
: > "$PLIST"
"$ROOT/verify.sh" --after-restart > /dev/null 2>&1
assert_eq "$(cat "$T/order" 2> /dev/null)" "file-gone" "the login agent's file is deleted before the agent is stopped"
out="$(GH_KEY=none "$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a GitHub that refuses this Mac's SSH key fails the run"
assert_contains "$out" "FAIL  GitHub accepts this Mac's SSH key" "and names the line"
assert_contains "$("$ROOT/verify.sh" 2>&1)" "ok    GitHub accepts this Mac's SSH key" "a healthy Mac's SSH greeting passes its line"
# The sign-in check asks gh-axi, never gh auth status (a gh that fails on auth must not matter).
# Intent (the captain's error): verify.sh run over SSH, where gh cannot read its
# keychain, failed this line although runner-up's session is signed in.
stub gh '[ "$1" = auth ] && exit 1; exit 0'
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 0 "run where gh cannot read its keychain (as over SSH), a signed-in Mac passes"
assert_contains "$out" "ok    GitHub sign-in works" "the sign-in line answers for the signed-in session"
touch "$T/signed-out"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a Mac with no GitHub sign-in fails the run"
assert_contains "$out" "FAIL  GitHub sign-in works" "and names the line"
rm "$T/signed-out"

# Intent (the captain): the Infisical CLI must answer on a work computer. On one,
# infisical was installed in Homebrew's folder, but Terminal's login shell had
# no such folder on PATH, so infisical login said command not found.
assert_contains "$("$ROOT/verify.sh" 2>&1)" "ok    infisical runs by name in a fresh login shell" "infisical on a login shell's PATH passes its line"
write_zshenv 0
# verify.sh's own PATH finds infisical here, as lib/common.sh's does on a Mac.
out="$(PATH="$T/bin:$T/homebrew/bin:$PATH" "$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "infisical installed but off a login shell's PATH fails the run"
assert_contains "$out" "FAIL  infisical runs by name in a fresh login shell" "and names the line"
write_zshenv

# On a work computer, a gate's lint step "npx --yes @biomejs/biome@... lint"
# stopped with "npx: command not found" because Node.js was not installed.
assert_contains "$("$ROOT/verify.sh" 2>&1)" "ok    npx runs by name in a fresh login shell" "npx in Homebrew's folder passes its line"
# A Mac whose machine stage ran before node was added to its Homebrew list.
mv "$T/homebrew/bin/npx" "$T/npx"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "no npx in a login shell fails the run"
assert_contains "$out" "FAIL  npx runs by name in a fresh login shell (projects' gates lint with it)" "and names the line"
mv "$T/npx" "$T/homebrew/bin/npx"

assert_contains "$("$ROOT/verify.sh" 2>&1)" "ok    chrome-devtools-axi runs by name in a fresh login shell" "chrome-devtools-axi in the Nix system's folder passes its line"
# A Mac whose system was built before chrome-devtools-axi was added. A check
# that read verify.sh's own PATH would pass here on a Mac set up with it.
mv "$T/system/bin/chrome-devtools-axi" "$T/chrome-devtools-axi"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "no chrome-devtools-axi in a login shell fails the run"
assert_contains "$out" "FAIL  chrome-devtools-axi runs by name in a fresh login shell" "and names the line"
mv "$T/chrome-devtools-axi" "$T/system/bin/chrome-devtools-axi"
assert_contains "$("$ROOT/verify.sh" 2>&1)" "ok    lavish-axi runs by name in a fresh login shell" "lavish-axi in the Nix system's folder passes its line"
# A Mac whose system was built before lavish-axi was added.
mv "$T/system/bin/lavish-axi" "$T/lavish-axi"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "no lavish-axi in a login shell fails the run"
assert_contains "$out" "FAIL  lavish-axi runs by name in a fresh login shell" "and names the line"
mv "$T/lavish-axi" "$T/system/bin/lavish-axi"
assert_contains "$("$ROOT/verify.sh" 2>&1)" "ok    Google Chrome is installed" "an installed Google Chrome passes its line"
rmdir "$T/chrome"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a Mac without Google Chrome fails the run"
assert_contains "$out" "FAIL  Google Chrome is installed (chrome-devtools-axi drives it)" "and names the line"
mkdir "$T/chrome"

: > "$T/infisical-args"
out="$("$ROOT/verify.sh" 2>&1)"
assert_contains "$out" "ok    the PraiseLineup nightly's own Infisical login is in $HR_NIGHTLY_LOGIN, mode 600" "a kept login passes its line"
assert_contains "$out" "ok    Infisical accepts the PraiseLineup nightly's own login" "and Infisical accepting it passes its line"
assert_not_contains "$out" "$SECRET" "verify.sh never shows the client secret"
assert_not_contains "$(cat "$T/infisical-args")" "$SECRET" "nor puts it on infisical's command line"
chmod 644 "$HR_NIGHTLY_LOGIN"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a login others can read fails the run"
assert_contains "$out" "FAIL  the PraiseLineup nightly's own Infisical login is in $HR_NIGHTLY_LOGIN, mode 600" "and names the line"
assert_eq "$(mode_of "$HR_NIGHTLY_LOGIN")" "-rw-r--r--" "and verify.sh leaves the file as it found it"
chmod 600 "$HR_NIGHTLY_LOGIN"; cp "$HR_NIGHTLY_LOGIN" "$T/login"
# Its client secret deleted in Infisical.
printf 'INFISICAL_UNIVERSAL_AUTH_CLIENT_ID=%s\nINFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET=%s\n' "$ID" 0000000000000000000000000000000000000000000000000000000000000000 > "$HR_NIGHTLY_LOGIN"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a login Infisical refuses fails the run"
assert_contains "$out" "FAIL  Infisical accepts the PraiseLineup nightly's own login (Infisical said: Invalid credentials)" "and the line gives Infisical's reason"
rm "$HR_NIGHTLY_LOGIN"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a Mac without the login fails the run"
assert_contains "$out" "FAIL  the PraiseLineup nightly's own Infisical login is in" "on the file's line"
assert_contains "$out" "FAIL  Infisical accepts the PraiseLineup nightly's own login (there is none: run bash setup.sh projects)" "and on Infisical's, which names the stage that gives it"
mv "$T/login" "$HR_NIGHTLY_LOGIN"

# Intent (the captain): verify.sh checks that the idle-sweep agent is
# loaded, and notes, never fails on, an open Infinitary window.
out="$("$ROOT/verify.sh" 2>&1)"
assert_contains "$out" "ok    idle-sweep login agent is loaded" "a loaded idle-sweep agent passes its line"
assert_not_contains "$out" "an Infinitary window is open" "and no window means no note"
out="$(AGENT=none "$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "an idle-sweep agent launchd does not know fails the run"
assert_contains "$out" "FAIL  idle-sweep login agent is loaded" "and names the line"
# Intent (the owner's ask for a daily baseline refresh on every work computer): verify.sh checks that baseline's launchd job
# baseline-refresh is loaded.
out="$("$ROOT/verify.sh" 2>&1)"
assert_contains "$out" "ok    baseline-refresh login agent is loaded" "a loaded baseline-refresh job passes its line"
out="$(REFRESH=none "$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a Mac whose launchd does not know baseline-refresh fails the run"
assert_contains "$out" "FAIL  baseline-refresh login agent is loaded" "and names the line"
# Intent (the captain's standing direction that no-mistakes is never used): a
# Mac that still has what no-mistakes left fails, so it is not read as set up.
out="$("$ROOT/verify.sh" 2>&1)"
assert_contains "$out" "ok    no-mistakes is gone" "a Mac with no no-mistakes left passes its line"
mkdir -p "$HOME/.no-mistakes"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a Mac that still has ~/.no-mistakes fails the run"
assert_contains "$out" "FAIL  no-mistakes is gone" "and names the line"
rmdir "$HOME/.no-mistakes"
mkdir -p "$HOME/.claude/skills/no-mistakes"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a Mac that still has the /no-mistakes agent skill fails the run"
rmdir "$HOME/.claude/skills/no-mistakes"
out="$(NM_RUNNING=1 "$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 1 "a Mac with a no-mistakes process running fails the run"
assert_contains "$out" "FAIL  no-mistakes is gone" "and names the line"
# The real process list of a Mac with a window open: the window, and the work's two processes.
APP="/Users/builder/Library/Application Support/infinitary/work/app/Infinitary.app/Contents/MacOS/Infinitary"
stub pgrep 'case "$*" in *"-x no-mistakes"*) [ -n "${NM_RUNNING-}" ]; exit ;; esac
echo 4831; echo 13009; echo 48892'
stub ps "case \"\$*\" in
  *'-p 4831'*comm=*) echo '$APP' ;;  *'-p 4831'*args=*) echo '$APP' ;;  *'-p 4831'*lstart=*) echo 'Sat Dec  5 09:38:55 2026    ' ;;
  *'-p 13009'*comm=*) echo '$APP' ;; *'-p 13009'*args=*) echo '$APP work run' ;;
  *'-p 48892'*comm=*) echo '$APP' ;; *'-p 48892'*args=*) echo '$APP work connect --from-home --home x' ;;
esac"
out="$("$ROOT/verify.sh" 2>&1)"; rc=$?
assert_eq "$rc" 0 "an open window does not fail the run"
assert_contains "$out" "note  an Infinitary window is open (pid 4831, since Sat Dec  5 09:38:55 2026)" "it is a note naming the window and when it started"
assert_not_contains "$out" "pid 13009" "the work's own processes are not named"
assert_not_contains "$out" "pid 48892" "none of them"
done_tests
