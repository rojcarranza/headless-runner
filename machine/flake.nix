{
  description = "A Mac that takes tasks and iOS CI: headless layer plus the tools every task needs";

  inputs = {
    # The one place the six tools are pinned, with flake.lock (see AGENTS.md);
    # stages/machine.sh reads the headless commit back from flake.lock.
    headless.url = "github:kunchenguid/headless/e9168b7977b39c488241fbfb62bbb12268cd2862";
    nixpkgs.follows = "headless/nixpkgs";
    nix-darwin.follows = "headless/nix-darwin";
    # These two keep their own nixpkgs: runner-up needs a newer Go than most.
    runner-up.url = "github:kunchenguid/runner-up/v0.1.13";
    no-mistakes.url = "github:kunchenguid/no-mistakes/v1.111.0";
    # Not a flake: gh-axi.nix builds it. A bump also needs a new pnpmDeps hash there.
    gh-axi = { url = "github:kunchenguid/gh-axi/gh-axi-v0.1.52"; flake = false; };
    # Not a flake: chrome-devtools-axi.nix builds it, at the dotfiles' tag. A bump
    # also needs a new pnpmDeps hash there; its engine's version is in chrome-devtools-mcp.nix.
    chrome-devtools-axi = { url = "github:kunchenguid/chrome-devtools-axi/chrome-devtools-axi-v0.1.46"; flake = false; };
    # Not a flake: lavish-axi.nix builds it, at the dotfiles' tag. A bump also
    # needs a new pnpmDeps hash there.
    lavish-axi = { url = "github:kunchenguid/lavish-axi/lavish-axi-v0.1.100"; flake = false; };
  };

  outputs = inputs@{ headless, nix-darwin, ... }: {
    # headless's apply step builds darwinConfigurations.machine.
    darwinConfigurations.machine = nix-darwin.lib.darwinSystem {
      specialArgs = { inherit inputs; };
      modules = [ headless.darwinModules.headless ./machine.nix ];
    };
  };
}
