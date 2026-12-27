#!/usr/bin/env bash
# Runs the shipped setup.sh from several copies of the scripts on one Mac, in
# the order each case gives: one case a line in, one answer a line out. The
# Mac's commands and headless are the stand-ins of tests/lib.sh.
#
# A case, its words split by single spaces, is the Mac before the first run:
#   new        nothing ran yet
#   marked-A1  an earlier setup.sh applied version 1 of machine/ from copy A
#   unnamed-1  one from before marks named their copy applied version 1
#   stopped-1  an earlier setup.sh took version 1 and stopped, which left no mark
# and then its runs, such as B2:all:finished:
#   B2   from copy B (of A, B and C), whose machine/ is at version 2 by then
#   way  all (setup.sh), machine or skills (that stage named) or stage
#        (stages/machine.sh started by itself)
#   end  where the machine stage stops, should it run: early (before it takes
#        machine/), halfway (through copying it), taken (at headless's first
#        step) or finished
#
# An answer: after each run, whether it finished and which version of machine/
# the Mac's config folder then holds; mixed for files of two versions.
#
# proofs.sh starts this with sh, which reads no bash on Linux.
[ -n "${R4_IN_BASH-}" ] || R4_IN_BASH=1 exec bash "$0"
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../tests/lib.sh"
export HR_PASSWORD="made-up-$$" # made for this run, as the keys are
make_key "$T/own"; make_key "$T/other"
# A cp that stops after the first file of machine/ when the case asks for it.
mv "$T/tools/cp" "$T/cp"
cat > "$T/tools/cp" << CP
#!/bin/bash
if [ -n "\${STOP_HALFWAY-}" ] && [ "\${!#}" = "\$HR_STATE/config/builder/" ]; then
  "$T/cp" "\$1" "\${!#}"; exit 1
fi
exec "$T/cp" "\$@"
CP
chmod +x "$T/tools/cp"

# Two files carry the version: the one cp copies first, and machine.nix.
FIRST="$(cd "$ROOT/machine" && printf '%s\n' *.nix | sed -n 1p)"
# version DIR: the version of the machine/ files in DIR.
version() {
  local one two
  [ -f "$1/$FIRST" ] || { echo nothing; return; }
  one="$(sed -n 's/^# version //p' "$1/$FIRST")"; two="$(sed -n 's/^# version //p' "$1/machine.nix" 2> /dev/null)"
  if [ "$one" = "$two" ]; then echo "$one"; else echo mixed; fi
}
# set_version DIR NUMBER
set_version() {
  local f
  for f in "$FIRST" machine.nix; do { cat "$ROOT/machine/$f"; echo "# version $2"; } > "$1/$f"; done
}

answer() {
  local mac="$1" start="$2" config marks s copy way end run ends answers=""
  shift 2
  make_work_mac "$mac"
  config="$HR_STATE/config/builder" marks="$HR_STATE/done"
  cp "$T/own" "$HOME/.ssh/id_ed25519"; cp "$T/own.pub" "$HOME/.ssh/id_ed25519.pub"
  cp "$T/other.pub" "$mac/checkout/keys/first-mate.pub"
  for copy in A B C; do cp -R "$mac/checkout" "$mac/$copy"; done
  # The other stages are done, so a run of all is the machine stage and the restart.
  mkdir -p "$marks"
  for s in "$mac"/A/stages/*.sh; do s="${s##*/}"; [ "$s" = machine.sh ] || printf '%s\n' "$mac/A" > "$marks/${s%.sh}"; done
  if [ "$start" != new ]; then
    mkdir -p "$config"; cp "$mac"/A/machine/* "$config/"; set_version "$config" 1
    jq -Rn '{ user: "builder", hostName: "builder", sshKeys: [inputs], keyOnlySsh: true }' "$T/own.pub" "$T/other.pub" > "$config/settings.json"
  fi
  case "$start" in marked-A1) printf '%s\n' "$mac/A" > "$marks/machine" ;; unnamed-1) : > "$marks/machine" ;; esac

  for run in "$@"; do
    IFS=: read -r copy way end <<< "$run"
    set_version "$mac/${copy%?}/machine" "${copy#?}"; copy="$mac/${copy%?}"
    printf '%s\n' "$HR_PASSWORD" > "$mac/password"; rm -rf "$mac/no-tailscale-app"
    unset STOP_HALFWAY
    case "$end" in
      early) mkdir "$mac/no-tailscale-app" ;;     # the stage stops beside the Tailscale app
      halfway) export STOP_HALFWAY=1 ;;
      taken) echo another-password > "$mac/password" ;; # headless's first step gets a wrong one
    esac
    case "$way" in
      all) set -- "$copy/setup.sh" ;;
      stage) set -- "$copy/stages/machine.sh" ;;
      *) set -- "$copy/setup.sh" "$way" ;;
    esac
    ends=stopped
    bash "$@" < /dev/null > "$mac/out" 2>&1 && ends=finished
    answers="$answers${answers:+, }$ends with $(version "$config")"
  done
  echo "$answers"
}
answer_cases answer
