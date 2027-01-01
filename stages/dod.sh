#!/usr/bin/env bash
# Stage dod: mise, dod and the tools roj's mise.toml pins, so a crewmate on this
# Mac can run `mise exec -- dod check --static` in roj before pushing.
# Needs no password: Homebrew belongs to the user the machine stage ran as.
# shellcheck source=lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
# shellcheck source=lib/clone.sh
. "$HR_ROOT/lib/clone.sh"
require_apple_silicon_mac

brew="${HR_BREW:-/opt/homebrew/bin/brew}"
# mise from Homebrew: the copy in the flake's nixpkgs cannot reach Sigstore,
# which it checks some of roj's tools with.
if ! command -v mise > /dev/null; then
  [ -x "$brew" ] || die "Homebrew is not installed; run bash setup.sh machine, then bash setup.sh dod"
  "$brew" install mise
fi

# dod for every folder, since roj's mise.toml does not name it. Never pinned:
# a dod older than its newest release judges nothing, and mise hides a release
# for its first 24 hours unless its minimum age is zero. A file of this
# stage's own in conf.d leaves the user's config.toml alone.
conf="$HOME/.config/mise/conf.d/headless-runner.toml"
mkdir -p "$(dirname "$conf")"
printf '%s\n' '# Written by headless-runner (stages/dod.sh); a rerun replaces it.' \
  '[tools]' \
  '"github:rojcarranza/dod" = { version = "latest", minimum_release_age = "0s" }' > "$conf"

roj="$(clone_latest rojcarranza/roj)"
cd "$roj"
mise install
# install leaves an older dod in place.
mise upgrade github:rojcarranza/dod
said="$(mise exec -- dod --version)"
version="${said##* }"
version_ge "$version" "$DOD_MIN" || die "dod is $version, older than $DOD_MIN; see what else sets github:rojcarranza/dod with mise ls github:rojcarranza/dod, then run bash setup.sh dod again"
say "dod $version and roj's pinned tools are installed"
