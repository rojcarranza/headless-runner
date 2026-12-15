# The stages

`bash setup.sh` runs these stages, in order.
Finished stages are skipped, except a `machine` stage whose `machine/` has changed since it ran (see [Running it again, changing it, undoing it](rerun-change-undo.md)).

| Stage | What runs | What only you do |
| --- | --- | --- |
| `account` | Checks admin and secure token, turns on Remote Login, makes the user's SSH key and `~/Dev/github.com` | Paste the public key of the computer that will add this one in Infinitary (once). It must be that computer's key, not this Mac's own: the stage refuses the own key |
| `machine` | headless: Nix, FileVault off, auto sign-in, never asleep (lid closed too), key-only SSH, Tailscale, the shared CI tools (`gh` with `gh-axi`, which the scripts use for every GitHub call except sign-in), `chrome-devtools-axi` (agents' browser tool; it drives the installed Google Chrome, headless), `lavish-axi` (agents' editor for HTML artifacts), the Infisical CLI (`infisical`, for secrets), Node.js from Homebrew (`node`, `npm` and `npx`, which projects' gates lint with), Homebrew's folder at the end of every shell's PATH (after the Nix tools), and a Rancher Desktop defaults profile; it opens Rancher Desktop once so Docker exists | Approve the Tailscale page it opens; click Open in macOS's window when Rancher Desktop first starts; turn off key expiry for the computer in Tailscale's admin page; install Google Chrome if the Mac has none (`verify.sh` checks it) |
| `claude-code` | Claude Code, which Infinitary runs its work with, from Anthropic's native installer at `~/.local/bin/claude`; puts that folder on PATH in `~/.zshenv`, the only profile a non-interactive SSH command reads, and checks that `claude --version` answers there by name | Nothing now; you sign it in to Claude later, through Infinitary's setup card |
| `xcode` | Xcode from the App Store (27.1 or later), license, first launch, iOS platform, the iPhone 18 Pro and iPad Pro 11-inch (M5) simulators. Device Hub is part of Xcode | Sign in to the App Store |
| `runner-up` | Installs runner-up as a login agent with one host place on this Mac; makes this repository a clone at `~/Dev/github.com/rojcarranza/headless-runner` | Sign in to GitHub (`gh auth login` shows a code; gh-axi has no sign-in command, so this and `gh auth setup-git` are the only plain `gh` calls) |
| `github` | Adds GitHub's published SSH host keys to `~/.ssh/known_hosts`; if GitHub does not already greet this Mac's SSH key, copies the key and opens GitHub's new-key page, then checks that `ssh -T git@github.com` greets you, so projects with SSH addresses clone. The Mac gets no permission to manage your account | Paste the key on GitHub's page (title: the computer's name), press Add SSH key, then Return |
| `projects` | Runs every script in `projects/`; `praiselineup.sh` first gives PraiseLineup's nightly its own Infisical login (a Mac without one is asked for it, Infisical's EU cloud must accept it, and it is kept in `~/Library/Application Support/PraiseLineup/nightly/infisical-identity`, mode 600; a Mac with one has it checked again), then clones PraiseLineup, its backend and the dotfiles (a clone already there on a clean `main` is first brought up to date with GitHub, fast-forward only), links the review gate (`no-mistakes init`), makes the gate simulator, runs the gate unit tests and a trial nightly (the real nightly with `--no-post`, into a scratch folder that links that login, which its release archive stage reads the app's ids with; up to six hours) | Once per Mac, in Infisical: open the PraiseLineup project's Access Control, Machine Identities, add an identity with the role Viewer (or open the nightly's identity), add a client secret named after the computer, and paste the client id and client secret when the stage asks (neither is shown) |
| `idle-sweep` | Installs a login agent, `com.headless-runner.idle-sweep`, that runs `idle-sweep.sh` from the clone at `~/Dev/github.com/rojcarranza/headless-runner` every 10 minutes (see [What runs by itself](idle-sweep.md)), then runs it once. Needs no password | Nothing |
| `restart` | Restarts once; the Mac signs itself back in and `verify.sh` runs by itself, with a notification | Nothing |

Other forms:

- `bash setup.sh STAGE` runs one stage again.
- `bash setup.sh --no-restart` skips the restart.
- `bash setup.sh --list` shows what is done (`redo` beside the `machine` stage when `machine/` here differs from what it applied).
- `./verify.sh` reads every setting back and changes nothing.
