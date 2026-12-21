#!/usr/bin/env bash
# Stage baseline: the baseline program, whose gate command every project's
# push hook needs before a push. baseline's own install.sh does the work (a git
# copy of its main in ~/.baseline, the command in ~/.local/bin and the
# /baseline skill's link in ~/.claude/skills); it is
# fetched from GitHub each run, so a rerun brings the copy to GitHub's newest
# main, and --schedule makes baseline's own scheduler (a launchd agent on a Mac)
# refresh it daily, so a computer that is left alone still gets newer gate
# fixes; the option is safe to repeat. baseline stands alone, so this stage
# never touches the dotfiles. The
# claude-code stage already put ~/.local/bin on PATH in ~/.zshenv, which is
# why this stage comes after it.
# shellcheck source=lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
require_apple_silicon_mac

scratch="$(mktemp -d)"
trap 'rm -rf "$scratch"' EXIT
curl -fsSL https://raw.githubusercontent.com/rojcarranza/baseline/main/install.sh -o "$scratch/install.sh" \
  || die "could not fetch baseline's install script from GitHub; check the internet connection, then run bash setup.sh baseline again"
# Its own refusals (a copy with commits GitHub's main lacks, with changed files
# or off main, a link that leads elsewhere) are printed as it says them, and
# stop the stage.
sh "$scratch/install.sh" --schedule \
  || die "baseline's install script did not finish; what it said is above. Fix that, then run bash setup.sh baseline again"

# The shell an SSH command gets here: zsh -c, with sshd's short PATH (the
# tests name their own zsh in HR_ZSH). baseline prints its usage and exits 0
# for any --help, a copy without the gate command included, so the check reads
# the command's line in that usage. Whoever pushes runs baseline gate in such a
# shell first, and the push hook then reads the record it wrote.
help="$(env -i HOME="$HOME" PATH=/usr/bin:/bin:/usr/sbin:/sbin "${HR_ZSH:-/bin/zsh}" -c 'baseline --help' 2> /dev/null)" || help=""
grep -q '^  gate ' <<< "$help" \
  || die "baseline does not list a gate command by name in a non-interactive shell; check ~/.zshenv (the claude-code stage's PATH line) and that Python 3.9 or newer is installed, then run bash setup.sh baseline again"
say "baseline lists its gate command in SSH commands"
