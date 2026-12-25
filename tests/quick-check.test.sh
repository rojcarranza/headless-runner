#!/usr/bin/env bash
# shellcheck disable=SC2016 # the planted scripts are single-quoted on purpose
# Intent (removing the old gate tool: scripts/check.sh runs every kept check,
# ruff included): the quick checks pass the project as it is and fail on one new
# finding of each kind, naming where it is.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
# shellcheck disable=SC2046 # one variable name per word
unset $(git rev-parse --local-env-vars)

git -C "$ROOT" ls-files -z --cached --others --exclude-standard > "$T/list"
# project: a fresh copy of the project's files, as a git working copy.
project() {
  rm -rf "$T/project"
  mkdir "$T/project"
  tar -C "$ROOT" --null -T "$T/list" -cf - | tar -xf - -C "$T/project"
  git init -q "$T/project"
  # Nix reads only the files git tracks.
  git -C "$T/project" add -A
}
quick() { "$T/project/scripts/check.sh" --quick > "$T/out" 2>&1; }
# expect CHECK TEXT: the quick checks fail and print TEXT.
expect() {
  if quick; then fail "a new $1 finding fails the quick checks"; else pass "a new $1 finding fails the quick checks"; fi
  assert_contains "$(cat "$T/out")" "$2" "and names it"
}

project
if quick; then pass "the project passes the quick checks"; else fail "the project passes the quick checks: $(tail -5 "$T/out")"; fi

printf '#!/usr/bin/env bash\nif true; then\n' > "$T/project/scripts/new.sh"
expect "bash syntax" "scripts/new.sh: line 3: syntax error"
project; printf '#!/usr/bin/env bash\necho $1\n' > "$T/project/scripts/new.sh"
expect shellcheck "In scripts/new.sh line 2:"
project; printf 'TOKEN="%s"\n' "ghp_$(printf 'a%.0s' $(seq 1 36))" > "$T/project/lib/new.env"
expect "secret" "/lib/new.env:1:"
project; { echo '#!/usr/bin/env bash'; seq 2 1001 | sed 's/^/echo /'; } > "$T/project/scripts/new.sh"
expect "size" "fail: scripts/new.sh has 1001 lines"
project; printf 'import os\n' > "$T/project/scripts/new.py"
expect ruff "scripts/new.py:1:8: F401"
done_tests
