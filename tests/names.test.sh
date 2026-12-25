#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016,SC2034 # pass/fail helpers never fail; stand-ins are single-quoted on purpose
# Intent (the captain): the same scripts serve any Mac, so no script may name
# one computer. The name comes from the user running them.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
# /firstmate and its file are the skills repository's command, not a computer,
# so only those two spellings are taken out before the search.
NAMES='thirdmate|secondmate|firstmate|macbook'
hits="$(cd "$ROOT" && grep -rniE "$NAMES" setup.sh verify.sh stages projects lib machine scripts launchd .github \
  | sed -E -e 's#commands/firstmate\.md##g' -e 's#(^|[[:space:]])/firstmate([[:space:]]|$)#\1\2#g' \
  | grep -iE "$NAMES" || true)"
assert_eq "$hits" "" "no script, flake or workflow names a computer"
done_tests
