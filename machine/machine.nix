# What every task and iOS app needs, on top of the headless layer.
# settings.json (one per computer, from machines/<name>.json) holds the
# headless options: user, hostName, sshKeys, autoLogin, tailscale, extras.
{ inputs, pkgs, lib, config, ... }:
let
  system = "aarch64-darwin";
in
{
  headless = builtins.fromJSON (builtins.readFile ./settings.json);

  nixpkgs.hostPlatform = system;
  system.stateVersion = 6;

  environment.systemPackages = [
    inputs.runner-up.packages.${system}.default
    pkgs.git
    # gh-axi runs gh underneath, so gh stays installed beside it.
    pkgs.gh
    (pkgs.callPackage ./gh-axi.nix { src = inputs.gh-axi; })
    # Agents' browser tool. It drives the Google Chrome already in /Applications,
    # headless; this setup does not install Chrome.
    (pkgs.callPackage ./chrome-devtools-axi.nix {
      src = inputs.chrome-devtools-axi;
      chrome-devtools-mcp = pkgs.callPackage ./chrome-devtools-mcp.nix { };
    })
    # Editor for agents' HTML artifacts (lavish-axi), built as the dotfiles build it.
    (pkgs.callPackage ./lavish-axi.nix { src = inputs.lavish-axi; })
    pkgs.python3
    pkgs.jq
    pkgs.shellcheck
    # Java 11 or newer: PraiseLineup's push hook checks its TLA+ rules with it.
    pkgs.jdk21
  ];

  # Homebrew itself is installed by stages/machine.sh before the switch.
  # Rancher Desktop gives Docker, which PraiseLineup's scripts open themselves;
  # mas installs Xcode from the App Store. infisical is the secrets command
  # (infisical login, PraiseLineup's release upload and nightly); Infisical's own
  # tap ships each release as it lands, while nixpkgs trails it.
  # node gives node, npm and npx, which projects' gates run (npx --yes
  # @biomejs/biome@... lint). It comes from Homebrew, not the Nix system:
  # a program that cannot read the login shell falls back to a fixed PATH,
  # which lists /opt/homebrew/bin and not /run/current-system/sw/bin.
  # go and golangci-lint are what bam's push hook builds, tests and lints with;
  # its SETUP.md names these two formulas.
  homebrew = {
    enable = true;
    onActivation = {
      autoUpdate = false;
      upgrade = false;
      cleanup = "none";
    };
    taps = [ "infisical/get-cli" ];
    brews = [
      "mas"
      "infisical/get-cli/infisical"
      "node"
      "go"
      "golangci-lint"
    ];
    casks = [ "rancher" ];
  };

  # nix-darwin's /etc/zprofile leaves out macOS's path_helper, the only thing
  # that read /etc/paths.d/homebrew, so without this line brew and everything it
  # installs are "command not found" in Terminal and over SSH. Last, so the nix tools
  # above (git, python3) still come before Homebrew's copies.
  environment.systemPath = lib.mkAfter [ "${config.homebrew.prefix}/bin" ];

  # nix-darwin's Tailscale module writes /etc/resolver/ts.net as a link into the
  # Nix store, and tailscaled writes its own resolver files. Tailscale 1.104.5
  # cannot replace the linked file, so every DNS update logged "Tailscale failed
  # to set the DNS configuration of your device: openat ts.net: path escapes
  # from parent" and showed a health warning.
  environment.etc."resolver/ts.net".enable = false;

  # On a laptop, "never sleep" is not enough: the lid closing still sleeps it.
  # headless's own extras (power, Spotlight, Siri) stay as they are.
  system.activationScripts.postActivation.text = ''
    echo >&2 "headless-runner: keeping the Mac awake with the lid closed..."
    /usr/bin/pmset -a disablesleep 1
  '';
}
