#!/usr/bin/env bash
# setup.sh - one command that turns this Mac into a work computer for
# Infinitary tasks and iOS CI. Run it in Terminal as the admin user you made
# in System Settings. It skips stages that are done and picks up where it
# stopped when you run it again. A done machine stage runs again once machine/
# changes in the checkout that ran it, as with a git pull.
#
#   bash setup.sh            run every stage that is not done yet
#   bash setup.sh STAGE         run one stage again (account, retire-no-mistakes, machine,
#                            claude-code, cargo-path, skills, xcode, runner-up,
#                            github, dod, projects, idle-sweep, restart)
#   bash setup.sh --no-restart  everything except the final restart
#   bash setup.sh --list        show the stages and which are done
#
# The password is asked once, hidden, and lives only in this run's memory. One
# stage that does not use it runs without asking, as over SSH.
# shellcheck source=lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib/common.sh"
# shellcheck source=lib/config.sh
. "$HR_ROOT/lib/config.sh"

STAGES=(account retire-no-mistakes machine claude-code cargo-path skills xcode runner-up github dod projects idle-sweep restart)
# Only these stages use the password; the others never see it, among them
# projects, which runs PraiseLineup's scripts and the nightly.
PASSWORD_STAGES=" account machine xcode restart "

is_stage() {
  local s
  # Not a pipe into grep -q: it stops reading at the first match, and under
  # pipefail that would now and then call a real stage unknown.
  for s in "${STAGES[@]}"; do [ "$s" != "$1" ] || return 0; done
  return 1
}

usage() { sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; }

run_stage() {
  local s="$1"
  say "== stage: $s"
  if [[ "$PASSWORD_STAGES" == *" $s "* ]]; then
    HR_PASSWORD="$HR_PASSWORD" bash "$HR_ROOT/stages/$s.sh"
  else
    env -u HR_PASSWORD bash "$HR_ROOT/stages/$s.sh"
  fi
  # The restart stage ends the run; the others mark themselves done here.
  [ "$s" = restart ] || stage_mark "$s"
}

want="" restart=1
for a in "$@"; do
  case "$a" in
    -h | --help) usage; exit 0 ;;
    --list)
      for s in "${STAGES[@]}"; do
        if ! stage_done "$s"; then
          echo "todo   $s"
        elif [ "$s" = machine ] && changed="$(machine_changes)" && [ -n "$changed" ]; then
          echo "redo   $s (machine/ here differs from what it applied: $changed)"
        else
          echo "done   $s"
        fi
      done
      exit 0 ;;
    --no-restart) restart=0 ;;
    *) want="$a" ;;
  esac
done

require_apple_silicon_mac
if [ -n "$want" ]; then
  is_stage "$want" || die "unknown stage '$want'; stages are: ${STAGES[*]}"
  if [ "$want" = machine ]; then machine_undone; else stage_clear "$want"; fi
elif machine_taken && changed="$(machine_changes)" && [ -n "$changed" ]; then
  # From the checkout the Mac took machine/ from last, a changed machine/ is a
  # git pull or an edit made there, so the stage runs again. From another copy,
  # such as the first download, or when no checkout is known, this copy may be
  # the older one and running the stage would put its older system back, so the
  # person chooses. That holds for a stage that stopped before it was done too.
  # Both happen before the password is asked.
  from="$(machine_from)"
  if [ -z "$from" ]; then
    die "machine/ here differs from what the machine stage last applied on this Mac ($changed). Run bash setup.sh machine to apply it"
  elif ! [ "$from" -ef "$HR_ROOT" ]; then
    die "machine/ here differs from what the machine stage last applied on this Mac ($changed), and that run was from another copy: $from. Run bash setup.sh machine to apply this copy's machine/, or bash setup.sh from that copy to keep what the Mac has"
  fi
  say "machine/ changed since the machine stage last ran ($changed); running it again"
  machine_undone
fi
if [ -z "$want" ] || [[ "$PASSWORD_STAGES" == *" $want "* ]]; then need_password; fi

for s in "${STAGES[@]}"; do
  [ -z "$want" ] || [ "$s" = "$want" ] || continue
  if [ "$s" = restart ] && [ "$restart" = 0 ]; then say "skipping the restart"; continue; fi
  if stage_done "$s"; then say "stage $s is done; skipping"; continue; fi
  run_stage "$s"
done
say "finished"
