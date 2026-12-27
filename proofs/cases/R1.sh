#!/usr/bin/env bash
# Runs the shipped setup.sh, or the machine stage by itself, on each case: one
# case a line in, one answer a line out. The Mac's commands and headless are
# the stand-ins of tests/lib.sh; the keys are real ones made for the run.
#
# A case, its words split by single spaces:
#   way      all (setup.sh), account, machine (that stage named) or stage
#            (stages/machine.sh started by itself)
#   own key  own, or no-own on a Mac that has made none yet
#   account  done or todo
#   machine  todo, or done from here or elsewhere (another copy), with -changed
#            when machine/ here differs from what that run applied, and with
#            stopped- in front when that run stopped before the stage was done
#   machines/<name>.json and the saved settings: - for no file, else keyOnlySsh
#            (on, off or unset) and the sshKeys, such as on:own,other
#   keys/    - for no file, else files split by /, each its lines split by commas
# The key junk is a line with the shape of a key that holds none. The word own in
# keys/ or in settings needs a Mac that has its own key.
#
# An answer: whether the run finished, whether SSH then takes a password, and
# the sshKeys applied, in order.
#
# proofs.sh starts this with sh, which reads no bash on Linux.
[ -n "${R1_IN_BASH-}" ] || R1_IN_BASH=1 exec bash "$0"
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../tests/lib.sh"
export HR_PASSWORD="made-up-$$" # made for this run, as the keys are
for k in own other third; do make_key "$T/$k"; done
echo "ssh-ed25519 AAAAjunk junk" > "$T/junk.pub"

# key_lines NAME,NAME...: those keys, one a line.
key_lines() {
  local name
  for name in ${1//,/ }; do cat "$T/$name.pub"; done
}
# settings_file CASE-WORD FILE
settings_file() {
  [ "$1" != - ] || return 0
  mkdir -p "$(dirname "$2")"
  key_lines "${1#*:}" | jq -Rn --arg only "${1%%:*}" '{ user: "builder", hostName: "builder", sshKeys: [inputs] }
    + ({ on: { keyOnlySsh: true }, off: { keyOnlySsh: false }, unset: {} }[$only])' > "$2"
}
# applied_keys: the names of the keys headless applied, in order.
applied_keys() {
  local line name names=""
  while IFS= read -r line; do
    for name in own other third junk; do
      [ "$(cut -d' ' -f2 "$WORK_MAC/names/$name.pub")" != "$(cut -d' ' -f2 <<< "$line")" ] || names="$names${names:+,}$name"
    done
  done < <(jq -r '.sshKeys[]' "$WORK_MAC/applied")
  printf '%s' "$names"
}

answer() {
  local way="$2" own="$3" account="$4" machine="$5" file="$6" saved="$7" keys="$8"
  local c config marks s i=0 one ends=stopped ssh="password on" names="" run
  make_work_mac "$1"
  printf '%s\n' "$HR_PASSWORD" > "$WORK_MAC/password"
  c="$WORK_MAC/checkout" config="$HR_STATE/config/builder" marks="$HR_STATE/done"
  mkdir -p "$config" "$marks" "$WORK_MAC/names"
  for s in "$c"/stages/*.sh; do s="${s##*/}"; printf '%s\n' "$c" > "$marks/${s%.sh}"; done
  [ "$account" = "done" ] || rm "$marks/account"
  case "$machine" in
    todo) rm "$marks/machine" ;;
    *) cp "$c"/machine/* "$config/" ;;
  esac
  case "$machine" in *elsewhere*) printf '%s\n' "$WORK_MAC" > "$marks/machine" ;; esac
  case "$machine" in stopped-*) tr -d '\n' < "$marks/machine" > "$HR_STATE/machine-from"; rm "$marks/machine" ;; esac
  case "$machine" in *-changed) echo "# an older one" >> "$config/machine.nix" ;; esac
  [ "$own" = no-own ] || { cp "$T/own" "$HOME/.ssh/id_ed25519"; cp "$T/own.pub" "$HOME/.ssh/id_ed25519.pub"; }
  settings_file "$file" "$c/machines/builder.json"
  settings_file "$saved" "$config/settings.json"
  if [ "$keys" != - ]; then
    while IFS= read -r one; do i=$((i + 1)); key_lines "$one" > "$c/keys/$i.pub"; done < <(tr / '\n' <<< "$keys")
  fi

  case "$way" in
    all) run=("$c/setup.sh") ;;
    stage) run=("$c/stages/machine.sh") ;;
    *) run=("$c/setup.sh" "$way") ;;
  esac
  bash "${run[@]}" < /dev/null > "$WORK_MAC/out" 2>&1 && ends=finished
  if [ -f "$WORK_MAC/applied" ]; then
    # A Mac without a key of its own made one in this run.
    cp "$T"/*.pub "$WORK_MAC/names/"; cp "$HOME/.ssh/id_ed25519.pub" "$WORK_MAC/names/own.pub"
    # headless's keyOnlySsh is on unless the settings say false.
    [ "$(jq '.keyOnlySsh == false' "$WORK_MAC/applied")" = true ] || ssh="password off"
    names="$(applied_keys)"
  fi
  echo "$ends; $ssh; keys $names"
}
answer_cases answer
