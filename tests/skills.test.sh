#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016 # pass/fail helpers never fail; stand-ins are single-quoted on purpose
# Intent (the captain's filed task): a headless-runner stage clones
# rojcarranza/skills with clone_latest, links skills/new-project into
# ~/.claude/skills and ~/.agents/skills and commands/firstmate.md into
# ~/.claude/commands, and verify.sh checks the links. The stage is run over SSH
# after a merge, so it asks for no password and needs no terminal.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
export HOME="$T/home" HR_NAME=builder DEV_HOME="$T/home/Dev/github.com" HR_STATE="$T/state"
mkdir -p "$HOME"
printf '#!/bin/sh\n[ "$1" = -m ] && echo arm64 || echo Darwin\n' > "$T/bin/uname"; chmod +x "$T/bin/uname"

# A real repository laid out as rojcarranza/skills stands in for GitHub,
# through git's own URL rewriting.
export GIT_CONFIG_GLOBAL="$T/gitconfig"
git config --file "$GIT_CONFIG_GLOBAL" "url.file://$T/remote/.insteadOf" "https://github.com/"
git init -q --bare -b main "$T/remote/rojcarranza/skills.git"
git init -q -b main "$T/work"
publish() {
  mkdir -p "$T/work/skills/new-project" "$T/work/commands"
  printf -- '---\nname: new-project\n---\n%s\n' "$1" > "$T/work/skills/new-project/SKILL.md"
  printf '%s $ARGUMENTS\n' "$1" > "$T/work/commands/firstmate.md"
  git -C "$T/work" add -A
  git -C "$T/work" -c user.name=t -c user.email=t@example.com commit -q -m "$1"
  git -C "$T/work" push -q "$T/remote/rojcarranza/skills.git" main
}
publish v1

# As over SSH: no password in the environment and no terminal to ask on.
setup() { env -u HR_PASSWORD bash "$ROOT/setup.sh" skills < /dev/null > "$T/out" 2>&1; }
clone="$DEV_HOME/rojcarranza/skills"
links=("$HOME/.claude/skills/new-project" "$HOME/.agents/skills/new-project" "$HOME/.claude/commands/firstmate.md")
targets=("$clone/skills/new-project" "$clone/skills/new-project" "$clone/commands/firstmate.md")
# verify.sh checks far more than this stage sets; only the link lines are read.
link_lines() { bash "$ROOT/verify.sh" 2> /dev/null | grep 'leads into the skills clone'; }

setup; rc=$?
assert_eq "$rc" 0 "bash setup.sh skills finishes with no password and no terminal"
for i in 0 1 2; do assert_eq "$(readlink "${links[$i]}")" "${targets[$i]}" "${links[$i]#"$HOME/"} links into the clone"; done
assert_eq "$(link_lines | grep -c '^ok ')" 3 "verify.sh passes all three links"

publish v2
setup; rc=$?
assert_eq "$rc" 0 "a rerun over the links finishes"
assert_contains "$(cat "${links[0]}/SKILL.md")" v2 "and the skill is GitHub's newest"
assert_eq "$(cat "${links[2]}")" 'v2 $ARGUMENTS' "and so is the command"
[ ! -e "$clone/skills/new-project/new-project" ] && pass "and no link is made inside the clone" || fail "a rerun linked inside the clone"

# Someone's own command and skill are at two of the paths.
rm "${links[0]}" "${links[2]}"
mkdir "${links[0]}"; echo mine > "${links[2]}"
out="$(link_lines)"
assert_contains "$out" "FAIL  the link ~/.claude/skills/new-project leads" "verify.sh fails a folder in the skill's place"
assert_contains "$out" "ok    the link ~/.agents/skills/new-project leads" "while the other skill link still passes"
assert_contains "$out" "FAIL  the link ~/.claude/commands/firstmate.md leads" "and fails a file in the command's place"
setup && fail "something else at a link's path stops the stage" || pass "something else at a link's path stops the stage"
assert_contains "$(cat "$T/out")" "${links[0]} is already there" "and the stop names it"
[ -d "${links[0]}" ] && [ ! -L "${links[0]}" ] && [ -z "$(ls -A "${links[0]}")" ] && pass "and it is left as it was" || fail "the folder was changed"
rmdir "${links[0]}"
setup && fail "a file in the command's place stops the stage" || pass "a file in the command's place stops the stage"
assert_eq "$(cat "${links[2]}")" mine "and the file is left as it was"
rm "${links[2]}"
setup; assert_eq "$?" 0 "once moved away, the stage finishes"
[ -f "$HR_STATE/done/skills" ] && pass "and is marked done" || fail "the stage is not marked done"
done_tests
