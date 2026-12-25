#!/usr/bin/env bash
# Stage cargo-path: a shell that pushes finds cargo and cargo-clippy, which a
# project's push hook calls. rustup keeps them in ~/.cargo/bin, which no profile
# of a Mac set up here lists, so it goes on PATH in ~/.zshenv, the only profile
# a non-interactive SSH command reads. It installs no Rust: a Mac without it
# gets the line alone, ready for when rustup arrives. Needs no password.
# shellcheck source=lib/common.sh
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
require_apple_silicon_mac

# rustup's own order, ahead of the rest; written as is, zsh expands it.
# shellcheck disable=SC2016
line='export PATH="$HOME/.cargo/bin:$PATH"'
zshenv="$HOME/.zshenv"
if ! grep -qxF "$line" "$zshenv" 2> /dev/null; then
  [ ! -s "$zshenv" ] || [ -z "$(tail -c 1 "$zshenv")" ] || printf '\n' >> "$zshenv"
  printf '# Rust (cargo, cargo-clippy), for every zsh: push hooks call them\n%s\n' "$line" >> "$zshenv"
  say "put ~/.cargo/bin on PATH in ~/.zshenv"
fi

for tool in cargo cargo-clippy; do
  if [ ! -x "$HOME/.cargo/bin/$tool" ]; then
    say "$tool is not in ~/.cargo/bin; it will be found there once Rust puts it there"
    continue
  fi
  # The shell an SSH command gets here: zsh -c, with sshd's short PATH (the
  # tests name their own zsh in HR_ZSH).
  version="$(env -i HOME="$HOME" PATH=/usr/bin:/bin:/usr/sbin:/sbin "${HR_ZSH:-/bin/zsh}" -c "$tool --version" 2> /dev/null)" \
    || die "$tool does not run by name in a non-interactive shell; check ~/.zshenv and that ~/.cargo/bin/$tool --version works, then run bash setup.sh cargo-path again"
  say "$version runs by name in SSH commands"
done
