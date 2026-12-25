# Checks

`./scripts/check.sh` is the full run: `bash -n`, shellcheck, a secret scan, a size check, the script tests in `tests/` and the flake evaluating for an Apple silicon Mac.
It runs on Linux (with zsh) or a Mac and spends no GitHub Actions minutes.

A script test sees only its stand-ins and the few real tools `tests/lib.sh` lists, never the rest of the computer's PATH.
On a Mac these scripts set up, it therefore starts no real `gh` or `runner-up`, and a missing stand-in fails the same way there as on Linux.

The project follows the owner's baseline setup (`.baseline/profile.json`).
The quick check before a push is `baseline lint .`, which runs shellcheck, ruff, the baseline's secret scan and size check, and its test searches.
Ruff comes from the machine flake's pinned nixpkgs, so the quick check needs Nix.
It refuses any finding not listed in `.baseline-lint-known`.
`baseline gate` runs it as its lint and `./scripts/check.sh` as its tests, and never commits fixes.
The whole suite takes about 30 seconds, so every push runs all of it, and there is no separate nightly run.

## Size check

The size check fails when a code file passes 1,000 lines and warns from 900.
`.baseline-long-files` (path, tab, line count) lists the files over the 900-line warning line when it was written.
A listed file may shrink but never grow, and only a listed file may stay over 1,000 lines.
`scripts/size-check.py`, a standard-library copy of baseline's size check, reads the same list, so `./scripts/check.sh` runs without the baseline program.
Code files are known by their extension (`.sh`, `.nix`, `.py` and other languages), so documents and lock files never count.

## What the checks cannot prove

The checks run on Linux with stand-ins for macOS commands.
They cannot prove:

- that headless, Xcode, Homebrew, launchd and `systemsetup` behave on the Air as the scripts expect;
- that Anthropic's installer and macOS's own SSH and zsh do what the `claude-code` stage expects;
- that baseline's own install script leaves a `baseline` that lists its `gate` command in an SSH command, and that its `--schedule` loads the `baseline-refresh` job into launchd (replacing one already loaded) and the daily refresh runs, as the `baseline` stage expects;
- that Rancher Desktop opens on its first start (macOS may ask for one click) and then makes its `docker` command;
- that Claude Code lists the skill and the command the `skills` stage links (the checks read the links, and never start Claude Code);
- that GitHub greets this Mac's SSH key in the `github` stage;
- that a one-shot login agent started from an SSH session reads gh's sign-in from the keychain (the GitHub sign-in check relies on it);
- that SIGTERM closes the real Infinitary window;
- that `HIDIdleTime` reads the keyboard and mouse idle time as `ioreg` prints it;
- that `rdctl shutdown` quits Rancher Desktop and its VM, and that Rancher opens hidden again on the next job's start;
- that the pnpm-built `gh-axi`, `chrome-devtools-axi` and `lavish-axi` build for macOS and that chrome-devtools-axi starts Chrome there (nothing in the checks builds them; they only evaluate the flake);
- that Infisical's EU cloud accepts or refuses the nightly's login as the stand-in does (the stand-in prints what Infisical printed for a made-up login);
- that the `retire-no-mistakes` stage stops the real no-mistakes daemon (its `daemon stop --force` and `daemon uninstall --force`, and `pkill` by name) and that launchd unloads its launch agent (the checks use stand-ins that log the calls);
- that the machine stage removes nix-darwin's old `/etc/resolver/ts.net` link, that tailscaled then writes its own file there and that Tailscale's DNS health warning clears (the checks only evaluate the flake).

Only a run of `bash setup.sh` on the Air and its `verify.sh` prove that.
The manual workflow `.github/workflows/check.yml` runs `verify.sh` on a named computer through runner-up.
