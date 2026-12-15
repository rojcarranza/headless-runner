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
- Xcode's version is pinned in `pins.env`. headless, runner-up, no-mistakes, gh-axi,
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
- The quick check is `baseline lint .`: shellcheck and ruff (ruff from the
  machine flake's nixpkgs), the secret scan, the size check and the test
  searches, with today's findings listed in `.baseline-lint-known`.
- `./scripts/check.sh` is the full run: `bash -n`, shellcheck, the secret scan, the
  size check (`scripts/size-check.py`, which reads `.baseline-long-files`), the
  script tests in `tests/` (stand-ins print what macOS prints) and the machine
  flake evaluating for `aarch64-darwin`. It runs on Linux (with zsh). What only
  a run on a real Mac proves is listed in `docs/checks.md` under "What the checks
  cannot prove".
- A script test runs only its stand-ins (in `$T/bin`) and the real tools
  `tests/lib.sh` lists, never the rest of the computer's PATH, where a set-up
  Mac has the real gh, runner-up and no-mistakes.
  A program a script calls gets a stand-in in its test; add a tool to that list
  only when a test runs the real one on purpose.
  A zsh a test starts the way sshd or Terminal does still reads the computer's
  `/etc/zshenv`, so a command that shell runs must be found first in a folder
  the test's `~/.zshenv` puts on PATH.
- The gate runs the quick check as its lint and `./scripts/check.sh` as its tests.
- Pull requests go through the no-mistakes gate, like the rest of this setup.
<!-- baseline:start v2 - kept current by baseline -->
## Working rules
- Find or create the issue first. Name the branch `<type>/<short-topic>`.
- Run the quick check, then push once through the gate: no-mistakes.
- Secrets live in Infisical. Never commit one or put one on a command line.
- No code file over 1,000 lines.
- Keep the README and documents current in the same pull request.
- Read VISION.md before judging what is worth building, once it exists.
- Write and fix tests by the test rules in `~/.baseline/rules/test-rules.md`.
<!-- baseline:end -->
