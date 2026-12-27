#!/usr/bin/env bash
# Intent (a filed defect, and rule R1 in VISION.md): the machine stage run by
# itself, or on an existing machines/<name>.json, turned password sign-in over
# SSH off with only this Mac's own key let in, so no other computer could reach
# the Mac. proofs/cases/R1.sh owns which settings are refused, for every way of
# reaching the stage; this file owns what a refusal leaves behind and that the
# step it names gets the person through.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
export HR_PASSWORD="sentinel-password-9f3" # a fixture password, never a real one
make_key "$T/own"; make_key "$T/mate"
# mac NAME: a fresh Mac whose own key is there, as the account stage leaves it.
mac() {
  make_work_mac "$T/$1"
  printf '%s\n' "$HR_PASSWORD" > "$WORK_MAC/password"
  cp "$T/own" "$HOME/.ssh/id_ed25519"; cp "$T/own.pub" "$HOME/.ssh/id_ed25519.pub"
  FILE="$WORK_MAC/checkout/machines/builder.json" SAVED="$HR_STATE/config/builder/settings.json"
}
# settings FILE KEY.pub...: settings that turn password sign-in off, with those keys.
settings() {
  local to="$1"; shift
  mkdir -p "$(dirname "$to")"
  jq -Rn '{ user: "builder", hostName: "builder", sshKeys: [inputs], keyOnlySsh: true }' "$@" > "$to"
}
# Through a pipe, as the stage copies Tailscale's output with tee /dev/stderr,
# which would empty a file.
run() { bash "$WORK_MAC/checkout/setup.sh" machine 2>&1 | cat > "$T/out"; return "${PIPESTATUS[0]}"; }
# refused WHAT: the run stopped before any of headless's steps.
refused() {
  if run; then fail "$1 stops the machine stage"; else pass "$1 stops the machine stage"; fi
  assert_eq "$(grep -c '\.sh ' "$WORK_MAC/log")" 0 "and none of headless's steps ran"
}

mac no-key-file
refused "a Mac with no key file and no saved settings"
assert_contains "$(cat "$T/out")" "as keys/first-mate.pub" "it says which file to add"
cp "$T/mate.pub" "$WORK_MAC/checkout/keys/first-mate.pub"
if run; then pass "with that file added, the same command gets through"; else fail "with that file added, the same command gets through ($(cat "$T/out"))"; fi
assert_contains "$(cat "$WORK_MAC/applied")" "$(cut -d' ' -f2 "$T/mate.pub")" "and the other computer's key is applied"

mac own-key-only
settings "$FILE" "$T/own.pub"; settings "$SAVED" "$T/own.pub" "$T/mate.pub"
cp "$FILE" "$T/file"; cp "$SAVED" "$T/saved"
refused "a machines/builder.json with only this Mac's own key"
assert_contains "$(cat "$T/out")" "to sshKeys in $FILE" "it says which file to edit"
assert_eq "$(cat "$FILE")" "$(cat "$T/file")" "the person's file is left as it was"
assert_eq "$(cat "$SAVED")" "$(cat "$T/saved")" "and so are the settings this Mac has"

mac saved-only
settings "$SAVED" "$T/own.pub"
refused "a checkout without the file, on a Mac whose saved settings have only its own key,"
assert_contains "$(cat "$T/out")" "Copy $SAVED to $FILE" "it says how to change them"
done_tests
