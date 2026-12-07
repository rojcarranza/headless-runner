#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016 # pass/fail helpers never fail; the test file's start is single-quoted on purpose
# Intent (a filed defect): on a Mac these scripts set up, the script tests
# started the real gh auth login, runner-up and no-mistakes init in place of
# their stand-ins. A test runs only its stand-ins and the real tools
# tests/lib.sh lists, whatever this computer has on its PATH.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
# This computer's own tool folder, holding runner-up as a set-up Mac's Nix
# system folder does; a run of it leaves a mark.
mkdir -p "$T/computer"
printf '#!/bin/sh\ntouch "%s/real-runner-up-ran"\n' "$T" > "$T/computer/runner-up"
chmod +x "$T/computer/runner-up"

# A test file that has no runner-up stand-in, started with that folder on its PATH.
out="$(PATH="$T/computer:$PATH" bash -c '. "$1/tests/lib.sh"; runner-up; echo "exit $?"' _ "$ROOT" 2>&1)"
assert_contains "$out" "exit 127" "a program with no stand-in is not found, though this computer's PATH has it"
[ -e "$T/real-runner-up-ran" ] && fail "this computer's own runner-up was started" || pass "and this computer's own is never started"
done_tests
