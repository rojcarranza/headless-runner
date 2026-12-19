# shellcheck shell=bash disable=SC2034
# Test helpers: a scratch folder per test file and tiny assertions.
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
# Stand-ins go in $T/bin. A test's PATH is that folder and $T/tools, links to
# the real programs the tests run on purpose, and nothing else this computer
# has: on a Mac these scripts set up, its PATH holds the real gh, runner-up,
# no-mistakes and claude, and macOS's own folders hold launchctl and open. A
# program with no stand-in is then "command not found" on every computer, the
# Linux gate's included, never the real one. A test that runs another real
# program on purpose adds it to this list. lib/common.sh puts HR_TOOL_PATH
# first in place of the Mac's Nix and Homebrew tool folders.
mkdir -p "$T/bin" "$T/tools"
for t in awk basename bash cat chmod cmp cp cut dirname env git grep head id jq ln ls mkdir mktemp mv \
  nix python3 rm rmdir sed seq sh shellcheck sleep sort ssh-keygen tail tar touch tr wc zsh; do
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
# install_baseline HOME [nogate]: what baseline's install script leaves at
# ~/.local/bin/baseline. Like the real program, any argument list holding
# --help prints the usage and exits 0; the usage lists the gate command unless
# the copy is one from before it (nogate).
install_baseline() {
  mkdir -p "$1/.local/bin"
  {
    printf '#!/bin/sh\ncase " $* " in *" --help "*)\n'
    printf '  echo "baseline - one standard setup for personal projects"; echo "commands:"\n'
    printf '  echo "  check [--github] [project]  one line per rule"\n'
    [ "${2-}" = nogate ] || printf '  echo "  gate [project]              the one run before a push"\n'
    printf '  exit 0 ;;\nesac\nexit 2\n'
  } > "$1/.local/bin/baseline"
  chmod +x "$1/.local/bin/baseline"
}
