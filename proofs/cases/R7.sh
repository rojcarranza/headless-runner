#!/usr/bin/env bash
# Runs the shipped setup.sh on each case and looks for the password in every
# command line and file of the run: one case a line in, one answer a line out.
# The Mac's commands and headless are the stand-ins of tests/lib.sh.
#
# A case, its words split by single spaces:
#   stages    all, no-restart (setup.sh --no-restart) or the stage named
#   given     the password is in setup.sh's environment, or typed at its prompt
#   login-on or login-off, brew or no-brew: what the Mac has
#   other-key or no-key: what keys/ holds
#   password  which of the passwords below
#
# An answer: whether the run finished, whether a command line or a file held
# the password, how often sudo got it whole on standard input, and what got it
# by environment, in order.
#
# proofs.sh starts this with sh, which reads no bash on Linux.
[ -n "${R7_IN_BASH-}" ] || R7_IN_BASH=1 exec bash "$0"
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/../../tests/lib.sh"
make_key "$T/own"; make_key "$T/other"

# The programs the run finds, in place of $T/tools: each notes its command line
# in $KEEP and then starts the real one. rm keeps a copy there of what it
# deletes, so a file that is gone at the end of the run counts too.
mkdir "$T/noted"
# shellcheck disable=SC2016 # the stand-ins' own text, expanded when they run
for t in "$T"/tools/*; do
  name="${t##*/}"
  {
    printf '#!/bin/sh\nprintf "%%s\\n" "%s $*" >> "$KEEP/command-lines"\n' "$name"
    case "$name" in
      rm) echo 'mkdir -p "$KEEP/files/$$"; for f in "$@"; do [ ! -e "$f" ] || cp -R "$f" "$KEEP/files/$$/"; done' ;;
      bash) echo 'case "$1" in */stages/*.sh) [ -z "${HR_PASSWORD-}" ] || { s="${1##*/}"; echo "${s%.sh} got the password" >> "$WORK_MAC/log"; } ;; esac' ;;
    esac
    # This computer's rm may itself be a script that looks rm up on PATH.
    [ "$name" != rm ] || echo "PATH='$T/tools'"
    printf 'exec "%s" "$@"\n' "$(readlink "$t")"
  } > "$T/noted/$name"
  chmod +x "$T/noted/$name"
done

# shellcheck disable=SC2016 # a password with the marks a shell would expand
password_of() {
  case "$1" in
    plain) printf %s 'sentinel-password-9f3' ;;
    spaces) printf %s '  two  spaces 9f3 ' ;;
    quotes) printf %s 'it'\''s "9f3" $HOME \n %s' ;;
    dash) printf %s '-n -e 9f3' ;;
    accents) printf %s 'pässwörd-9f3' ;;
  esac
}
# type_in FILE COMMAND...: COMMAND with a terminal as its input, on which FILE is typed.
# The terminal echoes what is typed, and on macOS bash's read -s waits until someone
# has read that echo off the screen.
type_in() {
  python3 -I -c 'import os, pty, subprocess, sys, threading
screen, keyboard = pty.openpty()
def watch():
    while os.read(screen, 1024): pass
threading.Thread(target=watch, daemon=True).start()
os.write(screen, open(sys.argv[1], "rb").read())
sys.exit(subprocess.run(sys.argv[2:], stdin=keyboard).returncode)' "$@"
}

answer() {
  local stages="$2" given="$3" login="$4" brew="$5" keys="$6" password ends=stopped lines=clean files=clean run
  password="$(password_of "$7"; echo .)"; password="${password%.}"
  make_work_mac "$1"
  export KEEP="$1/kept" TMPDIR="$1/tmp"
  mkdir -p "$KEEP/files" "$TMPDIR" "$HR_STATE"
  printf '%s\n' "$password" > "$WORK_MAC/password"
  cp "$T/own" "$HOME/.ssh/id_ed25519"; cp "$T/own.pub" "$HOME/.ssh/id_ed25519.pub"
  [ "$login" = login-on ] || touch "$WORK_MAC/login-off"
  [ "$brew" = no-brew ] || { printf '#!/bin/sh\n' > "$HR_BREW"; chmod +x "$HR_BREW"; }
  [ "$keys" = no-key ] || cp "$T/other.pub" "$WORK_MAC/checkout/keys/first-mate.pub"

  run=("$T/tools/bash" "$WORK_MAC/checkout/setup.sh")
  case "$stages" in all) ;; no-restart) run+=(--no-restart) ;; *) run+=("$stages") ;; esac
  if [ "$given" = typed ]; then
    (export PATH="$T/bin:$T/noted"; type_in "$WORK_MAC/password" "${run[@]}")
  else
    HR_PASSWORD="$password" PATH="$T/bin:$T/noted" "${run[@]}" < /dev/null
  fi > "$KEEP/out" 2>&1 && ends=finished

  ! grep -qF -- "$password" "$WORK_MAC/log" "$KEEP/command-lines" || lines="hold the password"
  # Everything the run could write to: the Mac's folders and the files it deleted.
  ! grep -rqaF -- "$password" "$HOME" "$HR_STATE" "$WORK_MAC/checkout" "$TMPDIR" "$KEEP/files" || files="hold the password"
  echo "$ends; command lines $lines; files $files; sudo $(grep -cx 'sudo got the password' "$WORK_MAC/log");" \
    "environment $(sed -n '/^sudo /d; s/ got the password$//p' "$WORK_MAC/log" | tr '\n' ' ' | sed 's/ $//')"
}
answer_cases answer
