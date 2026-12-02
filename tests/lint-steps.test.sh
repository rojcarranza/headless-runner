#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016 # pass/fail helpers never fail; the new finding is single-quoted on purpose
# Intent (the owner's approved baseline plan, lint rules L3, L4 and L7): each
# language's code has a lint step, and each step names a finding's file and
# line, so baseline lint can list today's findings and refuse new ones. A step
# whose failure names no file and line is reported as broken instead.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"

# The steps run in a copy of the project's tracked files, with one new finding
# per language, as a change that adds a mistake would bring.
copy="$T/project"
mkdir -p "$copy"
git -C "$ROOT" ls-files -z | tar -C "$ROOT" --null -T - -cf - | tar -xf - -C "$copy"
printf '#!/usr/bin/env bash\necho $1\n' > "$copy/scripts/new-finding.sh"
printf 'import os\n' > "$copy/scripts/new_finding.py"

step() { jq -r --arg n "$1" '.lint_steps[$n] // empty' "$ROOT/.baseline/profile.json"; }
# expect_finding NAME PATH LINE: the step fails and names PATH:LINE first in a line.
expect_finding() {
  local command out rc
  command="$(step "$1")"
  [ -n "$command" ] || { fail "the profile has a $1 step"; return; }
  out="$(cd "$copy" && sh -c "$command" 2>&1)"
  rc=$?
  [ "$rc" != 0 ] && pass "$1 fails on a new finding" || fail "$1 fails on a new finding (exit 0)"
  grep -Eq "^(\./)?$2:$3[:[:space:]]" <<< "$out" \
    && pass "$1 names $2:$3" || fail "$1 names $2:$3 (got: $(head -3 <<< "$out"))"
}

expect_finding shellcheck scripts/new-finding.sh 2
if command -v nix > /dev/null; then
  expect_finding ruff scripts/new_finding.py 1
else
  echo "  nix is not installed; the ruff step, which takes ruff from the machine flake, is not tried" >&2
fi
done_tests
