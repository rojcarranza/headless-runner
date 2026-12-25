# headless-runner

Scripts that turn a spare Mac into a work computer for Infinitary tasks and iOS CI, with one command: `bash setup.sh`.

```text
$ bash setup.sh
Password for thirdmate (kept in memory for this run only):
headless-runner: == stage: account
headless-runner: Remote Login is on
headless-runner: == stage: machine
...
headless-runner: == stage: restart
headless-runner: restarting in 10 seconds; the Mac signs back in by itself and checks everything
```

A Mac, such as a MacBook Air, can take tasks from Infinitary's first mate and run iOS CI and nightly jobs only after many one-off settings: never asleep, signed in after a restart, SSH by key, Xcode and simulators.
Doing them by hand is slow and hard to repeat on a second Mac.
These scripts do all of it and stop only where you must sign in.

- **One command** - `bash setup.sh` runs every stage and skips the ones already done.
- **Safe to repeat** - run it again after a stop, a `git pull` or on a second Mac.
- **Read back** - `./verify.sh` checks every setting and changes nothing.

Built on [headless](https://github.com/kunchenguid/headless) and [runner-up](https://github.com/kunchenguid/runner-up) by Kun Chen.

## Run it

Before the scripts, two things only you can do at the Mac:

1. In System Settings, Users & Groups, **add an administrator** (for example `thirdmate`) and sign in as it.
   Make it in System Settings, not with a script: that gives it the secure token FileVault and updates need.
   The user's short name becomes the computer's name, its Tailscale name and its runner-up pool.
2. In Safari, sign in to GitHub, download this repository (Code, Download ZIP) and open the folder in Terminal.

Then:

```sh
bash setup.sh
```

It asks for the user's password once (hidden, kept in memory for the run) and opens each sign-in page for you.
Run it again if it stops, from the clone it makes at `~/Dev/github.com/rojcarranza/headless-runner` once the `runner-up` stage has run.
[The stages](docs/stages.md) lists what each one runs and what only you do.

Last, on the computer where the first mate lives, add the new computer in Infinitary by its Tailscale name (Infinitary's `docs/devices.md`).
Infinitary sends its own copy to the new computer, so nothing of it is installed here.
It brings no Claude Code, which is why the `claude-code` stage installs it.
Then sign it in to Claude and GitHub through its setup card.

## Quick start

```sh
bash setup.sh --list   # see which stages are done
bash setup.sh          # run the stages that are not done
./verify.sh            # read every setting back, change nothing
```

## Usage

```sh
bash setup.sh STAGE         # run one stage again
bash setup.sh --no-restart  # everything except the final restart
bash setup.sh --list        # stages and which are done
./verify.sh                 # check the settings
runner-up check-config      # check an app's workflow setup
```

- [Running it again, changing it, undoing it](docs/rerun-change-undo.md)
- [Adding an app](docs/adding-an-app.md)
- [Running an app's own GitHub Actions jobs here](docs/app-jobs.md)

## Documentation

- [The stages](docs/stages.md) - what each stage runs and what only you do.
- [How it works](docs/ARCHITECTURE.md) - the projects it builds on, and the version pins.
- [Where projects live](docs/projects.md) - the folder every clone uses.
- [Keeping work running while you use another account](docs/other-accounts.md) - Switch User, never Log Out.
- [What runs by itself](docs/idle-sweep.md) - the idle sweep.
- [Running it again, changing it, undoing it](docs/rerun-change-undo.md) - updates and removal.
- [Checks](docs/checks.md) - the test run, and what it cannot prove.
- [Security notes](docs/security.md) - what the Mac keeps and exposes.

## Contributing

Once per clone, run `git config core.hooksPath .githooks`: the push hook then runs the lint, the secret scan and the size check.
Run `./scripts/check.sh` before a push too: it adds the script tests and the flake evaluation, in a few minutes at most.
See [Checks](docs/checks.md) and `AGENTS.md`.

## License

No license file is in this repository yet.
