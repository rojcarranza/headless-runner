#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016 # pass/fail helpers never fail; stand-ins are single-quoted on purpose
# Intent (filed task: roj's dod tools on a work Mac): the dod stage puts mise,
# dod 0.1.0 or newer and the tools roj's mise.toml pins on the Mac, with no
# password, and leaves a person's own mise settings alone.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
export HOME="$T/home" HR_NAME=builder DEV_HOME="$T/home/Dev/github.com" HR_STATE="$T/state" HR_BREW="$T/brew" LOG="$T/log"
mkdir -p "$HOME/.config/mise"
printf '#!/bin/sh\n[ "$1" = -m ] && echo arm64 || echo Darwin\n' > "$T/bin/uname"; chmod +x "$T/bin/uname"

# A real repository stands in for rojcarranza/roj, through git's URL rewriting.
export GIT_CONFIG_GLOBAL="$T/gitconfig"
git config --file "$GIT_CONFIG_GLOBAL" "url.file://$T/remote/.insteadOf" "https://github.com/"
git init -q --bare -b main "$T/remote/rojcarranza/roj.git"
git init -q -b main "$T/work"
printf '[tools]\nshfmt = "3.15.0"\n' > "$T/work/mise.toml"
git -C "$T/work" add -A
git -C "$T/work" -c user.name=t -c user.email=t@example.com commit -q -m v1
git -C "$T/work" push -q "$T/remote/rojcarranza/roj.git" main

# mise as the stage calls it; `dod --version` prints what dod 0.1.0 printed.
cat > "$T/mise" << 'EOS'
#!/bin/sh
printf '%s|%s\n' "${PWD##*/Dev/github.com/}" "mise $*" >> "$LOG"
[ "$*" != install ] || [ -z "${MISE_FAIL-}" ] || exit 1
[ "$*" != "exec -- dod --version" ] || echo "dod ${DOD_SAYS:-0.1.0}"
EOS
printf '#!/bin/sh\nprintf "%%s\\n" "brew $*" >> "$LOG"\ncp "%s" "%s"\n' "$T/mise" "$T/bin/mise" > "$T/brew"
chmod +x "$T/mise" "$T/brew"

# As over SSH: no password in the environment and no terminal to ask on.
setup() { : > "$LOG"; env -u HR_PASSWORD bash "$ROOT/setup.sh" dod < /dev/null > "$T/out" 2>&1; }
in_roj() { printf 'rojcarranza/roj|mise %s\n' "$@"; }
own="$HOME/.config/mise/config.toml" conf="$HOME/.config/mise/conf.d/headless-runner.toml"
printf '[tools]\nnode = "24"\n' > "$own"

setup; rc=$?
assert_eq "$rc" 0 "a Mac without mise gets through the dod stage with no password"
assert_eq "$(head -n 1 "$LOG" | cut -d'|' -f2)" "brew install mise" "mise comes from Homebrew"
assert_eq "$(tail -n +2 "$LOG")" "$(in_roj install 'upgrade github:rojcarranza/dod' 'exec -- dod --version')" "the tools are installed, and dod brought up to date, in the roj clone"
assert_eq "$(grep '^"github:rojcarranza/dod"' "$conf")" '"github:rojcarranza/dod" = { version = "latest", minimum_release_age = "0s" }' "every folder gets the newest dod, its first day included"
assert_eq "$(cat "$own")" $'[tools]\nnode = "24"' "the person's own mise settings are left alone"
[ -f "$HR_STATE/done/dod" ] && pass "and the stage is marked done" || fail "the stage is not marked done"

setup; rc=$?
assert_eq "$rc" 0 "a second run passes"
assert_not_contains "$(cat "$LOG")" "brew " "and installs mise no second time"

DOD_SAYS=0.0.9 setup && fail "a dod older than roj can use stops the stage" || pass "a dod older than roj can use stops the stage"
assert_contains "$(cat "$T/out")" "dod is 0.0.9, older than 0.1.0" "and says so"
[ ! -f "$HR_STATE/done/dod" ] && pass "and it is not marked done" || fail "a failed stage is marked done"

MISE_FAIL=1 setup && fail "a tool that does not install stops the stage" || pass "a tool that does not install stops the stage"
assert_not_contains "$(cat "$T/out")" "are installed" "and nothing claims the tools are there"

rm "$T/bin/mise" "$T/brew"
setup && fail "a Mac without Homebrew stops the stage" || pass "a Mac without Homebrew stops the stage"
assert_contains "$(cat "$T/out")" "run bash setup.sh machine, then bash setup.sh dod" "and says what to run"
done_tests
