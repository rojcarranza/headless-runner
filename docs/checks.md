# Checks

`./scripts/check.sh` is the full run: `bash -n`, shellcheck, a secret scan, a size check, ruff, the script tests in `tests/` and the flake evaluating for an Apple silicon Mac.
It runs on Linux (with zsh) or a Mac, needs Nix and spends no GitHub Actions minutes; the plan check below is the one job that runs on GitHub by itself.

A script test sees only its stand-ins and the few real tools `tests/lib.sh` lists, never the rest of the computer's PATH.
On a Mac these scripts set up, it therefore starts no real `gh` or `runner-up`, and a missing stand-in fails the same way there as on Linux.

## The plan check

`.github/workflows/plan-first.yml` runs on every pull request, on GitHub's Linux runner.
`scripts/plan-first.sh` refuses a change to code that [`VISION.md`](../VISION.md) lists under a rule with no proof yet, and `scripts/proofs.sh` runs every proof there is.
Both scripts and the workflow are copies from the `new-project` skill: change them only in a pull request of their own.
To run them here, commit, then `sh scripts/plan-first.sh guard origin/main` and `sh scripts/proofs.sh`.

A proof is in two parts.
`proofs/Rules/<rule>.lean` states the rule and proves it for every input of the design written there.
`proofs/cases/<rule>.sh` then runs the shipped scripts on the cases in `<rule>.txt`, and each answer must be the one the design gives; it says what a case and an answer mean.
The cases use the stand-ins in `tests/lib.sh`, as the script tests do, and need bash, git, jq, python3 and ssh-keygen.
`./scripts/check.sh` lints the case scripts and does not run the proofs.

## Quick checks and the push hook

`./scripts/check.sh --quick` is the first part of the full run: `bash -n`, shellcheck, the secret scan, the size check and ruff.
Ruff comes from the machine flake's pinned nixpkgs, so it needs Nix.

`.githooks/pre-push` runs the quick checks before a push; turn it on once per clone with `git config core.hooksPath .githooks`.
It refuses a push to any remote but `origin`, and a branch not named `<type>/<topic>` or `tmp/<topic>`.
It checks each pushed commit in its own temporary clone, so uncommitted files neither pass nor fail a push.
It skips deletions, `tmp/` branches and commits already on `origin`'s default branch.
The script tests and the flake evaluation are not part of it: run `./scripts/check.sh` before a push.

## Size check

The size check fails when a code file passes 1,000 lines and warns from 900.
`scripts/size-check.py` reads `.long-files` (path, tab, line count) when there is one.
A listed file may shrink but never grow, and only a listed file may stay over 1,000 lines.
No file is listed today.
Code files are known by their extension (`.sh`, `.nix`, `.py` and other languages), so documents and lock files never count.

## What the checks cannot prove

The checks run on Linux with stand-ins for macOS commands.
They cannot prove:

- that headless, Xcode, Homebrew, launchd and `systemsetup` behave on the Air as the scripts expect;
- that Anthropic's installer and macOS's own SSH and zsh do what the `claude-code` stage expects;
- that Rancher Desktop opens on its first start (macOS may ask for one click) and then makes its `docker` command;
- that Claude Code lists the skill and the command the `skills` stage links (the checks read the links, and never start Claude Code);
- that GitHub greets this Mac's SSH key in the `github` stage;
- that sshd on a real Mac refuses passwords and takes the keys as headless's settings say (the proof of R1 takes headless's word for both);
- that a one-shot login agent started from an SSH session reads gh's sign-in from the keychain (the GitHub sign-in check relies on it);
- that SIGTERM closes the real Infinitary window;
- that `HIDIdleTime` reads the keyboard and mouse idle time as `ioreg` prints it;
- that `rdctl shutdown` quits Rancher Desktop and its VM, and that Rancher opens hidden again on the next job's start;
- that the pnpm-built `gh-axi`, `chrome-devtools-axi` and `lavish-axi` build for macOS and that chrome-devtools-axi starts Chrome there (nothing in the checks builds them; they only evaluate the flake);
- that Infisical's EU cloud accepts or refuses the nightly's login as the stand-in does (the stand-in prints what Infisical printed for a made-up login);
- that Homebrew's mise installs dod and the tools roj's `mise.toml` pins (the `dod` stage's checks use stand-ins that log the calls);
- that the `retire-no-mistakes` stage stops the real no-mistakes daemon (its `daemon stop --force` and `daemon uninstall --force`, and `pkill` by name) and that launchd unloads its launch agent (the checks use stand-ins that log the calls);
- that the machine stage removes nix-darwin's old `/etc/resolver/ts.net` link and that tailscaled then writes its own file there (the checks only evaluate the flake).
  Tailscale's old health warning can outlive both; [Running it again](rerun-change-undo.md) says how to clear it.

Only a run of `bash setup.sh` on the Air and its `verify.sh` prove that.
The manual workflow `.github/workflows/check.yml` runs `verify.sh` on a named computer through runner-up.
