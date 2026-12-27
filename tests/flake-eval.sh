#!/usr/bin/env bash
# shellcheck disable=SC2015,SC2016,SC2034 # pass/fail helpers never fail; stand-ins are single-quoted on purpose
# Intent: the machine flake must evaluate for an Apple silicon Mac, with a
# config folder built the way setup.sh builds it (the person's own settings).
# Intent (the captain): a work computer gets the Infisical CLI. The machine
# stage installs it from Infisical's Homebrew tap, and every shell finds
# Homebrew's folder, after the Nix tools.
# Intent (the captain): a work computer gets chrome-devtools-axi from the
# machine flake, so every shell finds it in the Nix system's folder.
# Intent (the captain, filed task: lavish-axi on every work computer): a work
# computer gets lavish-axi from the machine flake, beside gh-axi and
# chrome-devtools-axi.
# Intent (the captain): the Nix Tailscale module must not write
# /etc/resolver/ts.net, which tailscaled writes itself.
# Intent (the captain): a work computer gets Node.js with npx, so a project's
# gate can run its npx lint step. The machine stage installs it from Homebrew.
# Intent (a filed defect: bam's push hook stopped on a runner Mac because
# golangci-lint was not installed): a work computer gets Go and golangci-lint.
# Intent (filed task: declare Java so PraiseLineup can push): a work computer
# gets a Java 11 or newer, which its TLA+ proofs need, from the machine flake.
# shellcheck source=tests/lib.sh
. "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
dir="$T/cfg"
# Its own state folder: ensure_machine_file reads the settings a Mac already has from there.
export HR_NAME=buildbox HR_STATE="$T/state"
. "$ROOT/lib/common.sh"
. "$ROOT/lib/config.sh"
make_key "$T/key"
KEY_FILE="$T/key" HR_ROOT="$T/repo"
mkdir -p "$T/repo/machines" "$T/repo/keys"
cp -r "$ROOT/machine" "$T/repo/machine"
ensure_machine_file
assemble_config "$dir"
drv="$(nix eval --raw "path:$dir#darwinConfigurations.machine.system.drvPath")"
case "$drv" in /nix/store/*-darwin-system-*.drv) pass "machine flake evaluates for aarch64-darwin" ;; *) fail "unexpected result: $drv" ;; esac

# The Brewfile the activation hands to brew bundle, and the PATH nix-darwin's
# /etc/zshenv gives every shell.
cfg="$(nix eval --json "path:$dir#darwinConfigurations.machine.config" \
  --apply 'c: { brewfile = c.homebrew.brewfile; path = c.environment.systemPath;
    tools = map (p: p.pname or p.name) c.environment.systemPackages;
    java = map (p: p.version) (builtins.filter (p: builtins.match ".*jdk.*" (p.pname or "") != null) c.environment.systemPackages); }')"
brewfile="$(jq -r .brewfile <<< "$cfg")" path="$(jq -r .path <<< "$cfg")"
assert_eq "$(jq -r '.tools | index("chrome-devtools-axi") != null' <<< "$cfg")" true "the Nix system installs chrome-devtools-axi"
assert_eq "$(jq -r '.tools | index("lavish-axi") != null' <<< "$cfg")" true "the Nix system installs lavish-axi"
assert_eq "$(jq -r '.tools | index("gh-axi") != null' <<< "$cfg")" true "and still installs gh-axi"
assert_contains "$brewfile" 'tap "infisical/get-cli"' "the Brewfile taps Infisical's own tap"
# Homebrew 6 and later load a non-official tap's formula only when it is trusted.
assert_contains "$brewfile" 'brew "infisical/get-cli/infisical", trusted: true' "and installs its infisical formula, trusted"
assert_contains "$brewfile" 'brew "node"' "the Brewfile installs Node.js (node, npm, npx)"
assert_contains "$brewfile" 'brew "go"' "the Brewfile installs Go"
assert_contains "$brewfile" 'brew "golangci-lint"' "and golangci-lint, which bam's push hook runs"
assert_eq "$(jq -r '.java | any(split(".")[0] | tonumber >= 11)' <<< "$cfg")" true "the Nix system installs Java 11 or newer"
assert_eq "${path##*:}" /opt/homebrew/bin "Homebrew's folder ends every shell's PATH"
assert_contains ":$path:" ":/run/current-system/sw/bin:" "the Nix system's tools stay on that PATH, so they come before Homebrew's"
etc="$(nix eval --json "path:$dir#darwinConfigurations.machine.config.environment.etc" --apply 'e: builtins.filter (n: e.${n}.enable) (builtins.attrNames e)' | jq -c .)"
assert_eq "$(nix eval --json "path:$dir#darwinConfigurations.machine.config" --apply 'c: c.services.tailscale.enable')" true "the machine runs the Nix tailscaled"
assert_eq "$(jq 'index("resolver/ts.net") != null' <<< "$etc")" false "no /etc/resolver/ts.net entry is enabled"
done_tests
