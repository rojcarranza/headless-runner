# shellcheck shell=bash
# window.sh - which processes are an Infinitary window; sourced by idle-sweep.sh and verify.sh.

INFINITARY_EXE='/Infinitary.app/Contents/MacOS/Infinitary'

# window_pids: the pid of each Infinitary process of this user that is a window.
# The work (work run, work connect) runs from the same executable, so a process
# counts only when its executable ends in /Infinitary.app/Contents/MacOS/Infinitary
# and its first argument, if any, is a flag. Any other first word is a
# subcommand: never touched. A process whose arguments do not start with its
# executable is skipped too, as the cut would be a guess.
window_pids() {
  local pid exe args rest
  for pid in $(pgrep -u "$(id -u)" -f "Infinitary\\.app/Contents/MacOS/Infinitary" 2> /dev/null); do
    [ "$pid" != "$$" ] || continue
    exe="$(ps -ww -p "$pid" -o comm= 2> /dev/null)"
    case "$exe" in /*"$INFINITARY_EXE") ;; *) continue ;; esac
    args="$(ps -ww -p "$pid" -o args= 2> /dev/null)"
    case "$args" in "$exe"*) ;; *) continue ;; esac
    rest="${args#"$exe"}"
    case "$rest" in
      "" | " -"*) echo "$pid" ;;
    esac
  done
}
