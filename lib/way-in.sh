# shellcheck shell=bash
# way-in.sh - keeps the machine stage from locking every other computer out:
# key-only SSH is applied only with another computer's key among the settings'
# sshKeys (rule R1 in VISION.md). sourced after common.sh and config.sh.

# key_prints [FILE]: the fingerprint of each public key in FILE, or on standard
# input. ssh-keygen skips a line that holds no usable key, which sshd would not
# let in either, and fails when there is none at all.
key_prints() { ssh-keygen -l -f "${1:--}" 2> /dev/null | awk '{ print $2 }' || true; }

# other_computer_gets_in SETTINGS: true when SETTINGS lets in a key that is not
# this Mac's own. Without the own key's .pub the two cannot be told apart, so
# the answer is no.
other_computer_gets_in() {
  local own keys
  own="$(key_prints "$KEY_FILE.pub")"
  [ -n "$own" ] || return 1
  keys="$(jq -r '.sshKeys[]?' "$1" | key_prints)"
  # Not a pipe into grep -q: it stops reading at the first match, and pipefail
  # would then turn a match into a failure.
  [ -n "$keys" ] && grep -qvxF -- "$own" <<< "$keys"
}

# require_way_in: stops the stage when the settings it is about to apply turn
# password sign-in off and let no other computer in. It runs before anything is
# written to $HR_CONFIG, which holds the settings the Mac has now.
require_way_in() {
  local file="$HR_ROOT/machines/$HR_NAME.json" saved="$HR_CONFIG/settings.json" made="" fix said trial safe=""
  local key="the public key of the computer that will add this one in Infinitary (there: cat ~/.ssh/id_ed25519.pub)"
  [ -f "$KEY_FILE.pub" ] || die "no $KEY_FILE.pub, this Mac's own public key; run bash setup.sh account first"
  if [ -f "$file" ]; then
    fix="Add $key to sshKeys in $file"
  elif [ -f "$saved" ]; then
    fix="Copy $saved to $file and add $key to its sshKeys"
  else
    made=1
    fix="Save $key as keys/first-mate.pub, on one line"
  fi
  # Its "wrote" line would be untrue after a refusal, which removes the file.
  said="$(ensure_machine_file)"
  trial="$(mktemp -d)"
  assemble_config "$trial"
  # headless reads a missing keyOnlySsh as true, so only false keeps passwords.
  if jq -e '.keyOnlySsh == false' "$trial/settings.json" > /dev/null || other_computer_gets_in "$trial/settings.json"; then
    safe=1
  fi
  rm -rf "$trial"
  if [ -n "$safe" ]; then
    [ -z "$said" ] || printf '%s\n' "$said"
    return 0
  fi
  # ensure_machine_file makes the file once, so one without the key would be
  # kept when the person adds the key to keys/.
  [ -z "$made" ] || rm -f "$file"
  die "these settings turn password sign-in over SSH off and hold no other computer's key, so every other computer would be turned away. Nothing was changed. $fix, then run bash setup.sh machine again"
}
