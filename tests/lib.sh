# shellcheck shell=bash disable=SC2034
# Test helpers: a scratch folder per test file and tiny assertions.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
# Stand-ins go in $T/bin. A test's PATH is that folder and $T/tools, links to
# the real programs the tests run on purpose, and nothing else this computer
# has: on a Mac these scripts set up, its PATH holds the real gh, runner-up
# and claude, and macOS's own folders hold launchctl and open. A
# program with no stand-in is then "command not found" on every computer, the
# Linux gate's included, never the real one. A test that runs another real
# program on purpose adds it to this list. lib/common.sh puts HR_TOOL_PATH
# first in place of the Mac's Nix and Homebrew tool folders.
mkdir -p "$T/bin" "$T/tools"
for t in awk basename bash cat chmod cmp cp cut dirname env git grep head id jq ln ls mkdir mktemp mv readlink \
  nix python3 rm rmdir sed seq sh shellcheck sleep sort ssh-keygen tail tar tee touch tr wc zsh; do
  p="$(type -P "$t")" && ln -s "$p" "$T/tools/$t"
done
export PATH="$T/bin:$T/tools" HR_TOOL_PATH="$T/bin"
FAILED=0
pass() { echo "  ok   $1"; }
fail() { echo "  FAIL $1" >&2; FAILED=1; }
assert_eq() { if [ "$1" = "$2" ]; then pass "$3"; else fail "$3 (got '$1', want '$2')"; fi; }
assert_contains() { if grep -qF -- "$2" <<< "$1"; then pass "$3"; else fail "$3 (no '$2' in: $1)"; fi; }
assert_not_contains() { if grep -qF -- "$2" <<< "$1"; then fail "$3 ('$2' found)"; else pass "$3"; fi; }
done_tests() { exit "$FAILED"; }
# mode_of FILE: FILE's permissions as ls shows them, such as -rw-------; stat's
# options differ between macOS and Linux. The tests name their own files, so
# ls's output is safe to read.
# shellcheck disable=SC2012
mode_of() { ls -ln "$1" | cut -c1-10; }
# make_key PATH: a real ed25519 key pair for fixtures; never reused elsewhere.
make_key() { ssh-keygen -q -t ed25519 -N '' -C fixture -f "$1"; }
# install_claude_native HOME VERSION: what Anthropic's native installer leaves,
# as a real install shows: the build in ~/.local/share/claude/versions, linked
# from ~/.local/bin/claude, printing what claude --version prints.
install_claude_native() {
  mkdir -p "$1/.local/share/claude/versions" "$1/.local/bin"
  printf '#!/bin/sh\necho "%s (Claude Code)"\n' "$2" > "$1/.local/share/claude/versions/$2"
  chmod +x "$1/.local/share/claude/versions/$2"
  ln -sfn "$1/.local/share/claude/versions/$2" "$1/.local/bin/claude"
}
# stand_in_ssh BIN: ssh as this Mac's sshd answers a command. The user's zsh
# (a real one) runs it non-interactively with sshd's short PATH, so it reads
# /etc/zshenv and ~/.zshenv and no other profile. /etc/zshenv is this
# computer's own, and on a set-up Mac it puts the real tools' folders on PATH,
# so a command a test runs there must be found first in a folder the test's
# ~/.zshenv puts on PATH. Fails the test when this computer has no zsh.
stand_in_ssh() {
  local zsh
  zsh="$(command -v zsh)" || { fail "zsh is needed: SSH commands on a Mac run in it"; return 1; }
  cat > "$1/ssh" << EOF
#!/bin/sh
while [ \$# -gt 0 ]; do case "\$1" in -o | -i) shift 2 ;; -*) shift ;; *) break ;; esac; done
shift
exec env -i HOME="\$HOME" PATH=/usr/bin:/bin:/usr/sbin:/sbin "$zsh" -c "\$*"
EOF
  chmod +x "$1/ssh"
}
# stand_in_infisical BIN ID SECRET: infisical 0.45.15 as Infisical's EU cloud
# answers `infisical login --method=universal-auth --plain --silent`: a token on
# stdout for the machine identity ID with the client secret SECRET, read from
# its environment and sent to https://eu.infisical.com; anything else gets the
# refusal Infisical printed for a made-up identity on 8 December 2026. Each
# command line it is given is added to $T/infisical-args.
stand_in_infisical() {
  cat > "$1/infisical" << EOF
#!/bin/sh
printf '%s\n' "\$*" >> "$T/infisical-args"
[ "\$1" = --version ] && { echo "infisical version 0.45.15"; exit 0; }
if [ "\$*" = "login --method=universal-auth --plain --silent" ] && [ "\${INFISICAL_DOMAIN-}" = https://eu.infisical.com ] \\
  && [ "\${INFISICAL_UNIVERSAL_AUTH_CLIENT_ID-}" = "$2" ] && [ "\${INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET-}" = "$3" ]; then
  echo fixture-access-token; exit 0
fi
echo 'error: unable to authenticate with universal auth [err=APIError: CallUniversalAuthLogin unsuccessful response [POST https://eu.infisical.com/api/v1/auth/universal-auth/login] [status-code=401] [reqId=req-eu-I3tqhWYGhG8ghC] [message="Invalid credentials"]].' >&2
printf "\nCheck your credentials or verify you're using the correct domain. Current domain: %s\n" "\${INFISICAL_DOMAIN:-https://app.infisical.com/api}" >&2
exit 1
EOF
  chmod +x "$1/infisical"
}
# stand_in_launchctl BIN: launchctl as macOS's launchd answers it for a login
# agent. bootstrap gui/UID PLIST starts the plist's ProgramArguments after
# returning, in the background, as a RunAtLoad job starts: in the signed-in
# session (IN_SIGNED_IN_SESSION=1, which a stand-in reading the login keychain
# checks), with launchd's short PATH and none of the caller's environment.
# The plist's EnvironmentVariables are not applied. Other subcommands succeed.
stand_in_launchctl() {
  cat > "$1/launchctl" << 'EOF'
#!/bin/bash
[ "$1" = bootstrap ] || exit 0
args=()
while IFS= read -r a; do args+=("$a"); done < <(sed -n '/<key>ProgramArguments<\/key>/,/<\/array>/p' "$3" \
  | grep -o '<string>[^<]*</string>' | sed 's|<string>\(.*\)</string>|\1|; s/&lt;/</g; s/&gt;/>/g; s/&amp;/\&/g')
env -i HOME="$HOME" PATH=/usr/bin:/bin:/usr/sbin:/sbin IN_SIGNED_IN_SESSION=1 "${args[@]}" > /dev/null 2>&1 &
EOF
  chmod +x "$1/launchctl"
}
# make_work_mac DIR: a Mac as the README leaves it before the first run, for a
# test that runs the real account, machine, xcode or restart stage through the
# real setup.sh. It sets HOME, HR_STATE, DEV_HOME, HR_NAME, HR_TAILSCALE_APP and
# HR_BREW (a Mac without Homebrew), and makes:
#   DIR/checkout  this repository's scripts; the other stages only pass
#   DIR/applied   where headless's apply step leaves the settings it switched to
#   DIR/log       one line for each command line a stand-in was given
#   DIR/password  what the account's password is; a stand-in given the password
#                 compares it with this file and logs "NAME got the password"
# The commands are macOS's own as these stages call them, on a Mac with nothing
# to ask: the command line tools there, Docker answering, and Remote Login on
# unless the test makes DIR/login-off.
make_work_mac() {
  local s
  WORK_MAC="$1"
  export WORK_MAC HOME="$1/home" HR_NAME=builder HR_STATE="$1/state" DEV_HOME="$1/home/Dev/github.com"
  export HR_TAILSCALE_APP="$1/no-tailscale-app" HR_BREW="$1/brew"
  mkdir -p "$HOME/.ssh" "$HOME/.rd/bin" "$1/checkout/machines" "$1/checkout/keys" "$DEV_HOME/kunchenguid"
  : > "$1/log"
  (cd "$ROOT" && tar -cf - setup.sh pins.env lib stages machine launchd) | tar -xf - -C "$1/checkout"
  for s in "$1"/checkout/stages/*.sh; do
    case "${s##*/}" in account.sh | machine.sh | xcode.sh | restart.sh) ;; *) printf 'exit 0\n' > "$s" ;; esac
  done
  # The commands and one headless for every Mac a test makes; the checkout pins its commit.
  [ -d "$T/headless" ] || { stand_in_mac_commands "$T/bin"; stand_in_headless "$T/headless"; }
  printf '#!/bin/sh\nexit 0\n' > "$HOME/.rd/bin/docker"; chmod +x "$HOME/.rd/bin/docker"
  cp -R "$T/headless" "$DEV_HOME/kunchenguid/headless"
  jq --arg rev "$(git -C "$T/headless" rev-parse HEAD)" '.nodes.headless.locked.rev = $rev' \
    "$ROOT/machine/flake.lock" > "$1/checkout/machine/flake.lock"
}
# stand_in_mac_commands BIN: the macOS commands make_work_mac names. sudo reads
# the password from standard input, as sudo -S does, and refuses a wrong one; it
# runs nothing but Remote Login's switch. sleep returns at once.
# shellcheck disable=SC2016,SC2028 # the stand-ins' own text, expanded when they run
stand_in_mac_commands() {
  local c
  for c in uname id sysadminctl xcode-select nc open curl mas xcodebuild xcrun sleep sudo; do
    printf '#!/bin/sh\nprintf "%%s\\n" "%s $*" >> "$WORK_MAC/log"\n' "$c" > "$1/$c"
    case "$c" in
      uname) echo '[ "$1" = -m ] && echo arm64 || echo Darwin' ;;
      id) echo 'case "$1" in -Gn) echo "staff admin everyone" ;; -u) echo 501 ;; *) echo builder ;; esac' ;;
      sysadminctl) echo 'echo "2026-11-22 sysadminctl[1:2] Secure token is ENABLED for user builder" >&2' ;;
      nc) echo '[ ! -e "$WORK_MAC/login-off" ]' ;;
      # Homebrew's installer, as text; it needs sudo's ticket and nothing else here.
      curl) echo 'echo ":"' ;;
      xcodebuild) echo '[ "$1" != -version ] || printf "Xcode 27.1\nBuild version 27A100\n"' ;;
      xcrun) echo 'case "$*" in
  "simctl list runtimes available") echo "iOS 27.1 (27.1 - 27A5000) - com.apple.CoreSimulator.SimRuntime.iOS-27-1" ;;
  "simctl list devices available") printf "    iPhone 18 Pro (AAAAAAAA-0000-0000-0000-000000000001) (Shutdown)\n    iPad Pro 11-inch (M5) (AAAAAAAA-0000-0000-0000-000000000002) (Shutdown)\n" ;;
esac' ;;
      sudo) echo 'IFS= read -r given; [ "$given" = "$(cat "$WORK_MAC/password")" ] || { echo "Sorry, try again." >&2; exit 1; }
echo "sudo got the password" >> "$WORK_MAC/log"
case "$*" in *"systemsetup -setremotelogin on") rm -f "$WORK_MAC/login-off" ;; esac' ;;
    esac >> "$1/$c"
    chmod +x "$1/$c"
  done
}
# stand_in_headless DIR: headless's four Mac steps as a Git repository. Each
# stops without this Mac's key pair, as headless does, and reads the password
# the way headless's secret-run.sh does (sh -c on what follows cmd: in
# headless.env); apply.sh leaves the settings it switched to in $WORK_MAC/applied.
# shellcheck disable=SC2016 # the stand-ins' own text, expanded when they run
stand_in_headless() {
  local s mac="$1/skills/headless/scripts/mac"
  mkdir -p "$mac"
  for s in connect admin apply tailscale; do
    {
      printf '#!/bin/sh\nprintf "%%s\\n" "%s.sh $*" >> "$WORK_MAC/log"\n' "$s"
      echo 'key="$(sed -n "s/^SSH_KEY=//p" "$1/headless.env")"; [ -f "$key" ] && [ -f "$key.pub" ] || { echo "headless: SSH_KEY $key or its .pub is missing" >&2; exit 1; }'
      echo 'given="$(sh -c "$(sed -n "s/^PASSWORD_REF=cmd://p" "$1/headless.env")")"'
      echo '[ "$given" = "$(cat "$WORK_MAC/password")" ] || { echo "headless: the store gave no password" >&2; exit 1; }'
      printf 'echo "%s.sh got the password" >> "$WORK_MAC/log"\n' "$s"
      [ "$s" != apply ] || echo 'cp "$1/settings.json" "$WORK_MAC/applied"'
    } > "$mac/$s.sh"
    chmod +x "$mac/$s.sh"
  done
  git init -q --template= -b main "$1"
  git -C "$1" add -A
  git -C "$1" -c user.name=t -c user.email=t@example.com -c commit.gpgsign=false commit -q -m "stand-in"
}
# answer_cases FUNCTION: runs FUNCTION DIR WORD... on each line of standard
# input, split into its words, and prints the answers in the order of the lines.
# Six run at a time, each in a shell of its own; DIR is a path no other case
# uses, for the Mac the case makes.
answer_cases() {
  local answer="$1" line n=0 w
  make_work_mac "$T/first" # what the Macs share is made before the shells start
  mkdir "$T/cases"
  while IFS= read -r line; do n=$((n + 1)); printf '%s\n' "$line" > "$T/cases/$n"; done
  for w in 1 2 3 4 5 6; do
    (
      i="$w"
      while [ "$i" -le "$n" ]; do
        # shellcheck disable=SC2046 # a case is its words
        "$answer" "$T/case$i" $(cat "$T/cases/$i") > "$T/cases/$i.answer"
        rm -rf "$T/case$i"
        i=$((i + 6))
      done
    ) &
  done
  wait
  for w in $(seq "$n"); do cat "$T/cases/$w.answer"; done
}
