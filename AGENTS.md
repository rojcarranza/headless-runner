# headless-runner: notes for agents

Scripts that turn a Mac into a work computer for Infinitary tasks and iOS CI.
The README explains how a person runs them; this file says how to change them.

- Clone projects to `~/Dev/github.com/<owner>/<repo>` (this repository to
  `~/Dev/github.com/rojcarranza/headless-runner`). Scripts clone only through
  `lib/clone.sh`, so every computer uses the same place. A project script
  uses `clone_latest`, so a rerun of the `projects` stage runs GitHub's newest
  `main`.
- No script names one computer. The computer's name is the short name of the
  user running `./setup.sh`; per-computer facts live in `machines/<name>.json`.
- No secret in any file: no password, token or private key. `setup.sh` asks the
  password once and keeps it in `HR_PASSWORD` in memory; headless reads it
  through its `cmd:` store. Sign-ins stay the person's steps.
  The one secret the scripts write is outside this repository: the PraiseLineup
  nightly's own Infisical login, which the person pastes in the `projects` stage
  and `lib/infisical.sh` keeps where PraiseLineup reads it, mode 600.
  A value of it never goes on a command line or into output.
- Xcode's version is pinned in `pins.env`. headless, runner-up, gh-axi,
  chrome-devtools-axi and lavish-axi are pinned in `machine/flake.nix` and
  `machine/flake.lock`; change both together (the machine stage runs headless's
  scripts from the commit in `flake.lock`). Do not edit `machine/flake.lock` by
  hand: `nix flake lock path:$PWD/machine`. The gate only evaluates the flake and
  never builds gh-axi, chrome-devtools-axi or lavish-axi: a bump of any needs a new
  `pnpmDeps` hash in its `machine/<tool>.nix` and a real `nix build` of it (also
  for aarch64-darwin). chrome-devtools-axi's engine, chrome-devtools-mcp, is
  pinned by version and hash in `machine/chrome-devtools-mcp.nix`. Keep
  chrome-devtools-axi, its engine and lavish-axi at the versions the dotfiles pin; never
  install them with npx or a tool's own `update` or `setup` command.
- Plain `gh` stays only for `gh auth login` and `gh auth setup-git`, which
  gh-axi has no command for; every other GitHub call goes through `gh-axi`.
- `./scripts/check.sh` is the full run: `bash -n`, shellcheck, the secret scan, the
  size check (`scripts/size-check.py`), ruff (from the machine flake's nixpkgs),
  the script tests in `tests/` (stand-ins print what macOS prints) and the machine
  flake evaluating for `aarch64-darwin`. It runs on Linux (with zsh) and needs Nix.
  What only a run on a real Mac proves is listed in `docs/checks.md` under "What
  the checks cannot prove".
- `.githooks/pre-push` runs `./scripts/check.sh --quick` (everything before the
  script tests) on each pushed commit. Turn it on once per clone with
  `git config core.hooksPath .githooks`.
- A script test runs only its stand-ins (in `$T/bin`) and the real tools
  `tests/lib.sh` lists, never the rest of the computer's PATH, where a set-up
  Mac has the real gh and runner-up.
  A program a script calls gets a stand-in in its test; add a tool to that list
  only when a test runs the real one on purpose.
  A zsh a test starts the way sshd or Terminal does still reads the computer's
  `/etc/zshenv`, so a command that shell runs must be found first in a folder
  the test's `~/.zshenv` puts on PATH.

## Working rules

- Find or create the issue first. Name the branch `<type>/<short-topic>`.
- Run `./scripts/check.sh`, then `git push origin <branch>`.
- Secrets live in Infisical. Never commit one or put one on a command line.
- No code file over 1,000 lines.
- Keep the README and documents current in the same pull request.

## Plan first

This project is planned before it is built, one stage at a time: `VISION.md`, `docs/PRD.md`, `docs/ARCHITECTURE.md`, `docs/BUILD-PLAN.md`.
A project whose `VISION.md` says `Size: small` has that one document.

- Run `sh scripts/plan-first.sh status` before you start. It names the open stage. Do that stage, then stop.
- A stage is approved when its document says `Status: approved <date>` on the main branch. The project owner approves it by merging the pull request that says so. Never merge it yourself, and never read a yes in a chat as the approval.
- Until the build plan is approved, write no product code, scaffold nothing, add no dependency or build file, and open no task or pull request for the build. Prototype and spike code stays in `docs/prototype/` and is thrown away.
- If asked to build before then, refuse, and name the document that is missing or not approved.
- A piece is done when its row in the build plan is marked `[x]`, its check passes, and `sh scripts/proofs.sh` accepts every rule it names. Never claim more than that output shows.
- A project whose `VISION.md` has a `Joined:` line had code before this plan. There a fix or a feature needs no piece, unless it touches code that `Covers` names for a rule no finished piece names. That change waits for the rule's proof.
- Only the owner drops or changes a rule to prove, by merging a pull request with documents alone.
- Never edit this section, `scripts/plan-first.sh`, `scripts/proofs.sh` or `.github/workflows/plan-first.yml` to get past a refusal.
