# shellcheck shell=bash
# config.sh - builds headless's config folder for this computer from the
# repository's machine/ flake and machines/<name>.json (or, in a checkout
# without that file, the settings this Mac already has). sourced after common.sh.

KEY_FILE="${KEY_FILE:-$HOME/.ssh/id_ed25519}"

# ensure_machine_file: machines/<name>.json, made once. It holds the user,
# the host name, the public keys allowed in by SSH and the sign-in choice -
# no secret. The keys are this user's own key (headless's scripts reach this Mac
# at 127.0.0.1 with it) and every public key in keys/.
# A checkout without the file on a Mac whose machine stage already ran (a fresh
# download, another working copy) makes none: assemble_config reapplies the
# settings this Mac has. A new file would hold only the keys that checkout's
# keys/ happens to have, and key-only SSH would turn away every other computer.
# Nor is the applied file copied here: a copy would go stale and, run again
# later, undo newer settings applied from another checkout.
ensure_machine_file() {
  local file="$HR_ROOT/machines/$HR_NAME.json" keys="" k
  [ ! -f "$file" ] || return 0
  if [ -f "$HR_CONFIG/settings.json" ]; then
    say "no machines/$HR_NAME.json here; reapplying the settings this Mac already has ($HR_CONFIG/settings.json). To change them, copy that file to machines/$HR_NAME.json, edit it and run the stage again"
    return 0
  fi
  [ -f "$KEY_FILE.pub" ] || die "no $KEY_FILE.pub; run the account stage first"
  for k in "$KEY_FILE.pub" "$HR_ROOT"/keys/*.pub; do
    [ -f "$k" ] || continue
    keys="$keys${keys:+, }$(jq -Rn --arg k "$(cut -d' ' -f1-3 < "$k" | head -n 1)" '$k')"
  done
  # shellcheck disable=SC2086 # keys is a list of JSON strings
  jq -n --arg user "$HR_NAME" --argjson keys "[$keys]" '{
    user: $user, hostName: $user, sshKeys: $keys, keyOnlySsh: true, autoLogin: true,
    tailscale: { enable: true },
    extras: { neverSleep: true, startAfterPowerLoss: true, wakeOnLan: true,
              powerNapOff: true, spotlightOff: true, siriOff: true } }' > "$file"
  say "wrote machines/$HR_NAME.json (public keys only)"
}

# assemble_config DIR: flake, settings and how to reach this Mac. headless.env
# only names where the password comes from: HR_PASSWORD in this run's memory.
assemble_config() {
  local dir="$1" settings="$HR_ROOT/machines/$HR_NAME.json"
  [ -f "$settings" ] || settings="$HR_CONFIG/settings.json"
  mkdir -p "$dir"
  # Every .nix file, so a package file machine.nix adds is never left behind.
  cp "$HR_ROOT"/machine/*.nix "$HR_ROOT/machine/flake.lock" "$dir/"
  # The stage assembles into $HR_CONFIG itself, where reapplied settings are
  # already in place; cp refuses to copy a file onto itself.
  [ "$settings" -ef "$dir/settings.json" ] || cp "$settings" "$dir/settings.json"
  cat > "$dir/headless.env" <<ENV
# How headless reaches this Mac: itself, by SSH. No secret is stored here.
ADDRESS=127.0.0.1
LOGIN=$HR_NAME
SSH_KEY=$KEY_FILE
PASSWORD_REF=cmd:printf '%s' "\$HR_PASSWORD"
TAILSCALE_KEY_REF=
TAILSCALE_LOGIN_SERVER=
ENV
}

# machine_changes: the machine/ files that differ from the copies the machine
# stage last applied, comma separated; nothing when this checkout's machine/ is
# what the Mac runs. assemble_config keeps those copies in $HR_CONFIG, and
# headless's apply leaves them as they were copied. A file dropped from
# machine/ needs no check: it was built only while flake.nix or machine.nix
# named it, and dropping it changed them.
machine_changes() {
  local f list=""
  for f in "$HR_ROOT"/machine/*.nix "$HR_ROOT/machine/flake.lock"; do
    cmp -s "$f" "$HR_CONFIG/${f##*/}" || list="$list${list:+, }${f##*/}"
  done
  printf '%s' "$list"
}

# Which checkout's machine/ the Mac took last (rule R4 in VISION.md). The done
# marker names it while the stage is done, and goes when the stage has to run
# again; $MACHINE_FROM keeps the name from then on, also through a stage that
# stops. It is empty while nobody can tell. The marker is read first: an older
# setup.sh writes only that one.
MACHINE_FROM="$HR_STATE/machine-from"
machine_from() {
  if stage_done machine; then stage_ran_from machine; else cat "$MACHINE_FROM" 2> /dev/null || true; fi
}
machine_from_is() { mkdir -p "$HR_STATE"; printf '%s' "$1" > "$MACHINE_FROM"; }

# machine_taken: true once the Mac took any checkout's machine/.
machine_taken() { stage_done machine || [ -s "$MACHINE_FROM" ] || compgen -G "$HR_CONFIG/*.nix" > /dev/null; }

# machine_undone: the machine stage has to run again. The name is kept before
# the marker that holds it goes.
machine_undone() { machine_from_is "$(machine_from)"; stage_clear machine; }

# take_machine: this checkout's machine/ and settings become the ones the Mac
# has. No checkout is named while the files are half copied, so a run stopped
# there leaves a Mac that asks which copy to apply.
take_machine() {
  machine_from_is ""
  stage_clear machine
  assemble_config "$HR_CONFIG"
  machine_from_is "$HR_ROOT"
}

# Rancher Desktop shows a first-run window, and starts no Docker until a person
# closes it, when it has no settings file and no deployment profile. A defaults
# profile skips that window, so the nightly's local server can start Docker with
# nobody at the screen. Settings: the Docker engine (moby), no Kubernetes.
# "version" is the settings version the profile is written at (10); Rancher
# Desktop migrates an older profile to its own current version on first open.
ensure_rancher_profile() {
  local profile="$HOME/Library/Preferences/io.rancherdesktop.profile.defaults.plist"
  [ ! -e "$profile" ] || return 0
  mkdir -p "$(dirname "$profile")"
  cat > "$profile" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>version</key><integer>10</integer>
  <key>containerEngine</key>
  <dict><key>name</key><string>moby</string></dict>
  <key>kubernetes</key>
  <dict><key>enabled</key><false/></dict>
</dict>
</plist>
PLIST
  say "wrote Rancher Desktop's defaults profile (no first-run window)"
}

# start_rancher_desktop: Rancher Desktop makes its docker command (~/.rd/bin/docker)
# only the first time it starts, and PraiseLineup's local server stops without it.
# Opened in view, once, while a person is at the screen: macOS asks them to click
# Open the first time an app installed by Homebrew starts. Waits up to 5 minutes
# for Docker to answer.
start_rancher_desktop() {
  local docker="$HOME/.rd/bin/docker" tries=0
  [ -x "$docker" ] && "$docker" info > /dev/null 2>&1 && return 0
  say "opening Rancher Desktop once; if macOS asks, click Open in its window"
  open -a "Rancher Desktop" || die "could not open Rancher Desktop; open it from Applications, then run bash setup.sh machine again"
  until [ -x "$docker" ] && "$docker" info > /dev/null 2>&1; do
    tries=$((tries + 1))
    [ "$tries" -lt 60 ] || die "Docker did not answer from Rancher Desktop; finish its window, then run bash setup.sh machine again"
    sleep 5
  done
  say "Docker answers"
}
