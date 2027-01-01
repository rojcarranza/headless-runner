# How it works

headless-runner is built on two projects by Kun Chen, which carry most of the knowledge:

- [headless](https://github.com/kunchenguid/headless) puts a Mac in an unattended state over SSH: never asleep, signs itself in after a restart, SSH by key only, Tailscale.
- [runner-up](https://github.com/kunchenguid/runner-up) takes GitHub Actions jobs and runs them on your own machines.

Kun's write-up of the approach is the reason the setup is layered this way: a small bootstrap, then nix-darwin with declarative Homebrew, owned small Macs as CI runners, fixed job slots.

## Versions

Versions are in `machine/flake.nix` with `machine/flake.lock` (headless, runner-up, gh-axi, chrome-devtools-axi, lavish-axi), `machine/chrome-devtools-mcp.nix` (the browser engine chrome-devtools-axi drives, in place of npx's newest) and `pins.env` (Xcode, and Claude Code's minimum).
chrome-devtools-axi, its engine and lavish-axi stay at the versions the dotfiles pin on the person's own Mac.

Some tools are left unpinned:

- The owner's `skills` repository: the `skills` stage links its newest `main`, so the skill and the command stay the same as on the owner's other computers.
- mise, from Homebrew, because the copy in the flake's nixpkgs cannot reach Sigstore, and dod, which judges nothing once a newer release is out. The `dod` stage installs both; roj's own `mise.toml` pins the tools dod runs there.
- Claude Code: Anthropic's native build keeps itself up to date.
  `pins.env` sets only a minimum, the first release that lists the newest models; the `claude-code` stage runs the installer again for an older one.
- The Infisical CLI comes from Infisical's own Homebrew tap, because nixpkgs trails its releases.
- Node.js comes from Homebrew, because Homebrew's folder, unlike the Nix system's, stays on the fallback PATH a program uses when it cannot read the login shell.
  A Mac keeps the version it first installed.
- Go and golangci-lint come from Homebrew too: bam's `SETUP.md` names those formulas, and a Mac likewise keeps the version it first installed.
