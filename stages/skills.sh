#!/usr/bin/env bash
# Stage skills: the owner's new-project skill and /firstmate command, from the
# skills repository, linked where coding agents look for them. They are links
# into the clone, so bringing the clone up to date updates them.
# Needs no password.
# shellcheck source=lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
# shellcheck source=lib/clone.sh
. "$HR_ROOT/lib/clone.sh"
require_apple_silicon_mac

skills="$(clone_latest rojcarranza/skills)"

# link_skill PATH LINK: LINK leads to PATH in the clone. A link that already
# does is kept; anything else there is someone's own and is never replaced.
link_skill() {
  local source="$skills/$1" link="$2"
  [ -e "$source" ] || die "$source is not in the skills clone; see the warning above if the clone was left as it is, then run bash setup.sh skills again"
  [ ! "$link" -ef "$source" ] || return 0
  [ ! -e "$link" ] && [ ! -L "$link" ] \
    || die "$link is already there and does not lead to $source; move it away, then run bash setup.sh skills again"
  mkdir -p "$(dirname "$link")"
  ln -s "$source" "$link"
  say "linked $link"
}
# Claude Code reads ~/.claude; other agents read ~/.agents.
link_skill skills/new-project "$HOME/.claude/skills/new-project"
link_skill skills/new-project "$HOME/.agents/skills/new-project"
link_skill commands/firstmate.md "$HOME/.claude/commands/firstmate.md"
say "the new-project skill and /firstmate are linked from $skills"
