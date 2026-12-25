#!/usr/bin/env bash
# shellcheck disable=SC2016 # the stand-in check script is single-quoted on purpose
# Intent (removing the old gate tool: the project's own push hook runs its quick
# checks, takes pushes to origin only and keeps the branch names). Rule: a push
# goes through only if it is to origin and every branch it creates or updates is
# named <type>/<topic> or tmp/<topic>, and each such commit passes the quick
# checks unless the branch is tmp/ or origin's default branch already has it.
# Deleting is never refused on origin.
# Bounded check: every push of one or two refs drawn from the names and commits
# below to origin, and of one ref to another remote.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
# A push from a hook or a linked worktree would otherwise point git elsewhere.
# shellcheck disable=SC2046 # one variable name per word
unset $(git rev-parse --local-env-vars)
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.invalid GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.invalid

repo="$T/repo"
git init -q "$repo"
mkdir "$repo/scripts"
# commit STATUS: a commit whose quick checks exit STATUS.
commit() {
  printf '#!/bin/sh\n[ "$1" = --quick ] || exit 1\nexit %s\n' "$1" > "$repo/scripts/check.sh"
  chmod +x "$repo/scripts/check.sh"
  git -C "$repo" add scripts
  git -C "$repo" commit -q --allow-empty -m "checks exit $1"
  git -C "$repo" rev-parse HEAD
}
# Failing checks on the default branch, so only the skip can let that commit through.
merged="$(commit 1)"
git -C "$repo" update-ref refs/remotes/origin/main "$merged"
passing="$(commit 0)"
failing="$(commit 1)"
# An uncommitted fix, which must not let the failing commit through.
printf '#!/bin/sh\nexit 0\n' > "$repo/scripts/check.sh"

names=(refs/heads/inf/topic refs/heads/tmp/topic refs/heads/main refs/heads/inf/Topic refs/tags/v1)
kinds=(deleted merged passing failing)
zero=0000000000000000000000000000000000000000
# sha_of KIND: the commit a push of that kind sends; all zeros deletes.
sha_of() {
  case "$1" in deleted) echo "$zero" ;; merged) echo "$merged" ;; passing) echo "$passing" ;; failing) echo "$failing" ;; esac
}

# allowed NAME KIND: whether the rule lets this one ref reach origin.
allowed() {
  [ "$2" = deleted ] && return 0
  case "$1" in
    refs/heads/tmp/topic) return 0 ;;
    refs/heads/inf/topic) [ "$2" != failing ] ;;
    *) return 1 ;;
  esac
}

tried=0 wrong=0
# push REMOTE WANT LINE...: run the hook as git does and compare.
push() {
  local remote="$1" want="$2" got=refused line
  shift 2
  for line in "$@"; do echo "${line% *} $(sha_of "${line#* }") ${line% *} $zero"; done > "$T/stdin"
  (cd "$repo" && sh "$ROOT/.githooks/pre-push" "$remote" url < "$T/stdin") > "$T/out" 2>&1 && got=allowed
  tried=$((tried + 1))
  [ "$got" = "$want" ] && return
  wrong=$((wrong + 1))
  [ "$wrong" -gt 5 ] || fail "push to $remote of $* is $got, want $want: $(cat "$T/out")"
}

lines=()
for name in "${names[@]}"; do for kind in "${kinds[@]}"; do lines+=("$name $kind"); done; done
for a in "${lines[@]}"; do
  one=refused; allowed "${a% *}" "${a#* }" && one=allowed
  push origin "$one" "$a"
  push backup refused "$a"
  for b in "${lines[@]}"; do
    two=refused
    [ "$one" = allowed ] && allowed "${b% *}" "${b#* }" && two=allowed
    push origin "$two" "$a" "$b"
  done
done
assert_eq "$wrong of $tried" "0 of 440" "every push of one or two refs follows the rule"
done_tests
