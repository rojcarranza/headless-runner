#!/usr/bin/env bash
# shellcheck disable=SC2015 # pass/fail helpers never fail
# Intent (a filed defect: PraiseLineup's nightly archive stage failed on a
# runner Mac these scripts set up, which had no Infisical sign-in; and the
# captain's choice there: a login of the nightly's own that can only read): the
# projects stage gives the nightly that login. It asks for the client id and
# client secret on the terminal, writes them only once Infisical accepts them,
# as the two lines PraiseLineup's archive stage reads (its docs/SECRETS.md), in
# a file only this user can read, and never shows them or puts them on a
# command line. A login already there is checked, not asked for again.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
export HOME="$T/home" HR_NAME=builder HR_TTY="$T/tty"
export HR_NIGHTLY_LOGIN="$HOME/Library/Application Support/PraiseLineup/nightly/infisical-identity"
DIR="$(dirname "$HR_NIGHTLY_LOGIN")"
mkdir -p "$HOME"
# A client id and client secret shaped as Infisical makes them (a UUID; 64 hex digits), made up for this test.
ID=59aaeb64-a218-419c-abf7-1b2074bf15a6
SECRET=8076819dd5b3e955b348b274a98bff9e19a5027fc558965956b3d16d1f87709d # baseline:allow-secret: a fixture client secret, never a real one
stand_in_infisical "$T/bin" "$ID" "$SECRET"
# The person types LINE... at the terminal.
types() { printf '%s\n' "$@" > "$HR_TTY"; }
step() { bash -c '. "$1/lib/common.sh"; . "$1/lib/infisical.sh"; ensure_nightly_login' _ "$ROOT" > "$T/out" 2>&1; }

# --- a new Mac: asked, accepted, written
types "$ID" "$SECRET"; : > "$T/infisical-args"
step; rc=$?
assert_eq "$rc" 0 "a Mac without the login gets through the step once Infisical accepts the pasted values"
assert_eq "$(cat "$HR_NIGHTLY_LOGIN")" "INFISICAL_UNIVERSAL_AUTH_CLIENT_ID=$ID
INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET=$SECRET" "the file holds the two lines the archive stage reads"
assert_eq "$(mode_of "$HR_NIGHTLY_LOGIN")" "-rw-------" "and only this user can read it"
assert_eq "$(ls -A "$DIR")" "infisical-identity" "and nothing else is left in the nightly folder"
assert_contains "$(cat "$T/out")" "Client secret: " "the step asks for the client secret"
assert_not_contains "$(cat "$T/out")" "$SECRET" "the client secret is never shown"
assert_not_contains "$(cat "$T/out")" "$ID" "nor the client id"
assert_eq "$(cat "$T/infisical-args")" "login --method=universal-auth --plain --silent" "infisical is given neither value on its command line"

# --- a Mac with the login already: checked, nothing asked, made private
chmod 644 "$HR_NIGHTLY_LOGIN"; cp "$HR_NIGHTLY_LOGIN" "$T/kept"; rm -f "$HR_TTY"
step; rc=$?
assert_eq "$rc" 0 "a Mac with an accepted login passes with no terminal to ask on"
assert_contains "$(cat "$T/out")" "Infisical accepts the PraiseLineup nightly's own login" "and says Infisical accepts it"
assert_eq "$(mode_of "$HR_NIGHTLY_LOGIN")" "-rw-------" "a login others could read is made private"
cmp -s "$HR_NIGHTLY_LOGIN" "$T/kept" && pass "and its values are left as they were" || fail "an accepted login was rewritten"

# --- a login already there that Infisical refuses (its client secret deleted)
printf 'INFISICAL_UNIVERSAL_AUTH_CLIENT_ID=%s\nINFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET=%s\n' "$ID" 0000000000000000000000000000000000000000000000000000000000000000 > "$HR_NIGHTLY_LOGIN"
cp "$HR_NIGHTLY_LOGIN" "$T/kept"
step && fail "a refused login stops the step" || pass "a refused login stops the step"
assert_contains "$(cat "$T/out")" "(Invalid credentials)" "with Infisical's reason"
cmp -s "$HR_NIGHTLY_LOGIN" "$T/kept" && pass "and the file is left for the person to replace" || fail "a refused login's file was changed"
printf 'INFISICAL_UNIVERSAL_AUTH_CLIENT_ID=%s\n' "$ID" > "$HR_NIGHTLY_LOGIN"
step && fail "a file without the client secret line stops the step" || pass "a file without the client secret line stops the step"
assert_contains "$(cat "$T/out")" "needs a INFISICAL_UNIVERSAL_AUTH_CLIENT_ID= and a INFISICAL_UNIVERSAL_AUTH_CLIENT_SECRET= line" "and names the two lines"
rm "$HR_NIGHTLY_LOGIN"

# --- values Infisical refuses, empty values and no terminal write nothing
types "$ID" 0000000000000000000000000000000000000000000000000000000000000000
step && fail "pasted values Infisical refuses stop the step" || pass "pasted values Infisical refuses stop the step"
assert_contains "$(cat "$T/out")" "Infisical refused that client id and client secret (Invalid credentials); nothing was written" "with Infisical's reason"
assert_eq "$(ls -A "$DIR")" "" "and no file is written"
types "" ""
step && fail "empty values stop the step" || pass "empty values stop the step"
assert_contains "$(cat "$T/out")" "was empty; nothing was written" "and say so"
rm -f "$HR_TTY"
step && fail "no terminal to ask on stops the step" || pass "no terminal to ask on stops the step"
assert_contains "$(cat "$T/out")" "run bash setup.sh projects in Terminal" "and says where to run it"
assert_eq "$(ls -A "$DIR")" "" "and no file is written"

# --- no infisical: the machine stage has not run
mv "$T/bin/infisical" "$T/infisical"; types "$ID" "$SECRET"
step && fail "a Mac without infisical stops the step" || pass "a Mac without infisical stops the step"
assert_contains "$(cat "$T/out")" "run bash setup.sh machine first" "and names the stage that installs it"
done_tests
