# headless-runner

Scripts that turn a Mac, such as a MacBook Air, into a work computer: it takes
tasks from Infinitary's first mate and runs iOS CI and nightly jobs. One
command, `bash setup.sh`, does it. It stops only where you must sign in.

It is built on two projects by Kun Chen, which carry most of the knowledge:

- [headless](https://github.com/kunchenguid/headless) puts a Mac in an
  unattended state over SSH: never asleep, signs itself in after a restart,
  SSH by key only, Tailscale.
- [runner-up](https://github.com/kunchenguid/runner-up) takes GitHub Actions
  jobs and runs them on your own machines.
- [no-mistakes](https://github.com/kunchenguid/no-mistakes), the pre-push check
  tool, the version the dotfiles pin.

Kun's write-up of the approach (a small bootstrap, then nix-darwin with
declarative Homebrew, owned small Macs as CI runners, fixed job slots) is the
reason the setup is layered this way. Versions are in `machine/flake.nix` with
`machine/flake.lock` (headless, runner-up, no-mistakes, gh-axi,
chrome-devtools-axi, lavish-axi), `machine/chrome-devtools-mcp.nix` (the browser engine
chrome-devtools-axi drives, in place of npx's newest) and `pins.env` (Xcode).
chrome-devtools-axi, its engine and lavish-axi stay at the versions the dotfiles pin on
the person's own Mac.
Claude Code is left unpinned: Anthropic's native build keeps itself up to date.
So is the Infisical CLI, which comes from Infisical's own Homebrew tap
(nixpkgs trails its releases), and Node.js, from Homebrew because Homebrew's
folder, unlike the Nix system's, stays on the fallback PATH the no-mistakes
gate uses when it cannot read the login shell; a Mac keeps the version it
first installed.

## Run it

Before the scripts, two things only you can do at the Mac:

1. In System Settings, Users & Groups, **add an administrator** (for example
   `thirdmate`) and sign in as it. Make it in System Settings, not with a
   script: that gives it the secure token FileVault and updates need. The
   user's short name becomes the computer's name, its Tailscale name and its
   runner-up pool.
2. In Safari, sign in to GitHub, download this repository (Code, Download ZIP)
   and open the folder in Terminal.

Then:

```sh
bash setup.sh
```

It asks for the user's password once (hidden, kept in memory for the run) and
opens each sign-in page for you. Run it again if it stops (from the clone it makes at `~/Dev/github.com/rojcarranza/headless-runner` once the `runner-up` stage has run); finished stages are
skipped, except a `machine` stage whose `machine/` has changed since it ran (see "Running it again, changing it, undoing it"). The stages, in order:

| Stage | What runs | What only you do |
| --- | --- | --- |
| `account` | Checks admin and secure token, turns on Remote Login, makes the user's SSH key and `~/Dev/github.com` | Paste the public key of the computer that will add this one in Infinitary (once). It must be that computer's key, not this Mac's own: the stage refuses the own key |
| `machine` | headless: Nix, FileVault off, auto sign-in, never asleep (lid closed too), key-only SSH, Tailscale, the shared CI tools (`gh` with `gh-axi`, which the scripts use for every GitHub call except sign-in), `chrome-devtools-axi` (agents' browser tool; it drives the installed Google Chrome, headless), `lavish-axi` (agents' editor for HTML artifacts), the Infisical CLI (`infisical`, for secrets), Node.js from Homebrew (`node`, `npm` and `npx`, which projects' gates lint with), Homebrew's folder at the end of every shell's PATH (after the Nix tools), and a Rancher Desktop defaults profile; it opens Rancher Desktop once so Docker exists | Approve the Tailscale page it opens; click Open in macOS's window when Rancher Desktop first starts; turn off key expiry for the computer in Tailscale's admin page; install Google Chrome if the Mac has none (`verify.sh` checks it) |
| `claude-code` | Claude Code, which Infinitary runs its work with, from Anthropic's native installer at `~/.local/bin/claude`; puts that folder on PATH in `~/.zshenv`, the only profile a non-interactive SSH command reads, and checks that `claude --version` answers there by name | Nothing now; you sign it in to Claude later, through Infinitary's setup card |
| `xcode` | Xcode from the App Store (27.1 or later), license, first launch, iOS platform, the iPhone 18 Pro and iPad Pro 11-inch (M5) simulators. Device Hub is part of Xcode | Sign in to the App Store |
| `runner-up` | Installs runner-up as a login agent with one host place on this Mac; makes this repository a clone at `~/Dev/github.com/rojcarranza/headless-runner` | Sign in to GitHub (`gh auth login` shows a code; gh-axi has no sign-in command, so this and `gh auth setup-git` are the only plain `gh` calls) |
| `github` | Adds GitHub's published SSH host keys to `~/.ssh/known_hosts`; if GitHub does not already greet this Mac's SSH key, copies the key and opens GitHub's new-key page, then checks that `ssh -T git@github.com` greets you, so projects with SSH addresses clone. The Mac gets no permission to manage your account | Paste the key on GitHub's page (title: the computer's name), press Add SSH key, then Return |
| `projects` | Runs every script in `projects/`; `praiselineup.sh` first gives PraiseLineup's nightly its own Infisical login (a Mac without one is asked for it, Infisical's EU cloud must accept it, and it is kept in `~/Library/Application Support/PraiseLineup/nightly/infisical-identity`, mode 600; a Mac with one has it checked again), then clones PraiseLineup, its backend and the dotfiles (a clone already there on a clean `main` is first brought up to date with GitHub, fast-forward only), links the review gate (`no-mistakes init`), makes the gate simulator, runs the gate unit tests and a trial nightly (the real nightly with `--no-post`, into a scratch folder that links that login, which its release archive stage reads the app's ids with; up to six hours) | Once per Mac, in Infisical: open the PraiseLineup project's Access Control, Machine Identities, add an identity with the role Viewer (or open the nightly's identity), add a client secret named after the computer, and paste the client id and client secret when the stage asks (neither is shown) |
| `idle-sweep` | Installs a login agent, `com.headless-runner.idle-sweep`, that runs `idle-sweep.sh` from the clone at `~/Dev/github.com/rojcarranza/headless-runner` every 10 minutes (see "What runs by itself"), then runs it once. Needs no password | Nothing |
| `restart` | Restarts once; the Mac signs itself back in and `verify.sh` runs by itself, with a notification | Nothing |

Other forms: `bash setup.sh STAGE` runs one stage again, `bash setup.sh --no-restart`
skips the restart, `bash setup.sh --list` shows what is done (`redo` beside the `machine` stage when `machine/` here differs from what it applied). `./verify.sh` reads
every setting back and changes nothing.

Last, on the computer where the first mate lives, add the new computer in
Infinitary by its Tailscale name (Infinitary's `docs/devices.md`). Infinitary
sends its own copy to the new computer, so nothing of it is installed here; it
brings no Claude Code, which is why the `claude-code` stage installs it. Then
sign it in to Claude and GitHub through its setup card.

## Where projects live

Every computer keeps projects at `~/Dev/github.com/<owner>/<repo>`, and
`DEV_HOME` points at `~/Dev/github.com`. Scripts clone only through
`lib/clone.sh`. Infinitary's own task working copies stay in Infinitary's folder.

A project script clones with `clone_latest`, so running the `projects` stage
again tries GitHub's newest `main`: a clone already there on its default
branch with no uncommitted changes is fetched and fast-forwarded first. A
clone on another branch, or with uncommitted changes, is left as it is and
the stage warns that its checks run that version. A `main` with commits
GitHub's lacks, or a fetch that fails, stops the stage.

## Keeping work running while you use another account

Infinitary starts work whenever the new user is signed in, including while
another user is at the screen (Infinitary's `docs/helper.md`, "In the
background"). runner-up and the nightly run in that same signed-in session.

- Use **Switch User** to reach your own account. Never **Log Out** of the new
  user: that stops its work until the next restart signs it back in.
- `./verify.sh`, run over SSH while you are in another account, reports that
  another user is at the screen and that runner-up and the simulator service
  still answer for the new user. Its GitHub sign-in line asks from the new
  user's signed-in session, where runner-up runs: gh keeps its sign-in in the
  login keychain, which macOS does not open to an SSH session.
- Unproven: iOS simulator UI tests may stall while another user has the screen.
  If the check above shows that, the nightly needs the new user at the screen.

## What runs by itself

`idle-sweep.sh` runs every 10 minutes from a login agent, as this user.
It logs one line per action in `~/Library/Logs/headless-runner-idle-sweep.log` and needs no password.
It does two things:

- **A window nobody uses is closed.**
  An Infinitary window is a process of this user running `Infinitary.app/Contents/MacOS/Infinitary` with no word after it.
  The work (`work run` and `work connect`) runs from the same program and is never touched.
  The window gets `kill -TERM` on its pid when another account is at the screen, or when this user is and the keyboard and mouse have been idle 60 minutes.
  It never quits the app by name (`osascript`, `killall`, `open -a`), because the work shares the app's identity.
  Text typed but not sent in a closed window is lost; the work's own agent keeps running.
- **Rancher Desktop's VM is stopped after 30 idle minutes.**
  This happens only while Rancher Desktop runs and `docker info` answers.
  A check is idle when no container but `praiselineup-test-pg` runs, that Postgres has no client connection, and no `with_local_server.sh`, `run-tests.sh` or `test-db.sh` process runs.
  Databases left by killed runs do not count and are never touched.
  After 3 idle checks in a row (30 minutes) and one more reading, it runs `rdctl shutdown`; the count is kept in `~/.headless-runner/idle-sweep/`.
  It never starts Rancher: PraiseLineup's `with_local_server.sh` opens it hidden when a job needs Docker.
  A job that starts Rancher in the few seconds of a shutdown fails once, and the next run starts it again.

`./verify.sh` checks that the agent is loaded and prints a note, never a failure, when a window is open.

## Running an app's own GitHub Actions jobs here

runner-up serves only this repository until you add another. To let an app's
workflows run on this Mac: add the app's `owner/repo` to `github.repos` in
`~/Library/Application Support/runner-up/config.json` (a running runner-up
applies the edit), then ask for this Mac in the workflow with
`runs-on: <the computer's name>`, which is the new user's short name and
runner-up's pool. Check it with `runner-up check-config`. Each job runs as the
new user, in its session (see Security notes).

## Adding an app

One script per app in `projects/`, run by the `projects` stage. Start from
`projects/praiselineup.sh`: clone with `clone_latest` from `lib/clone.sh`, then make what its
checks need.

## Running it again, changing it, undoing it

- Run `bash setup.sh` again any time; every stage is safe to repeat. A second Mac
  needs no code change: sign in there as its own administrator and run it.
- A Mac set up before a stage was added (such as `claude-code`) gets it with
  `git pull` in its clone, then `bash setup.sh`: only the stages not done yet run.
- A change to `machine/`, such as a tool added (gh-axi, chrome-devtools-axi, lavish-axi,
  infisical, node) or a version moved, reaches a Mac with `git pull` in its clone, then `bash setup.sh`.
  The `machine` stage keeps a copy of the `machine/` it applied, in `~/.headless-runner/config/<name>/`, and its done marker names the checkout it ran from.
  When this checkout's `machine/` differs from that copy and the stage last ran from this checkout, `setup.sh` names the changed files and runs the stage again.
  When the stage last ran from another copy, `setup.sh` stops before asking for the password and says so, because this copy may be the older one: `bash setup.sh machine` applies the copy you are in.
  On a Mac set up as above, the stage first ran from the download, before the `runner-up` stage made the clone, so the first `machine/` change pulled into the clone stops once this way.
  So does the first one on a Mac whose `machine` stage ran before markers named their checkout.
  After `bash setup.sh machine` in the clone, later changes apply by themselves.
- A change to another stage that is already done reaches it with `git pull`, then that stage by name:
  `bash setup.sh STAGE`.
- `machines/<name>.json` holds one computer's public settings (user, host name,
  public SSH keys, auto sign-in). Edit it, then `bash setup.sh machine`; `bash setup.sh` alone does not look for a settings edit.
  The checkout that first runs the `machine` stage makes it, the `runner-up` stage copies it to the clone, and `.gitignore` keeps it out of git, as it does `keys/*.pub`.
  A checkout without it (a fresh download on a Mac already set up, or another working copy) reapplies the settings the `machine` stage last applied, `~/.headless-runner/config/<name>/settings.json`, instead of making a new file.
  A new file would hold only this Mac's own key and that checkout's `keys/`, and key-only SSH would turn every other computer away.
- Undo the idle sweep: `launchctl bootout gui/$(id -u)/com.headless-runner.idle-sweep`, then delete `~/Library/LaunchAgents/com.headless-runner.idle-sweep.plist`.
- Undo: turn off auto sign-in in `machines/<name>.json` (`"autoLogin": false`)
  and run `bash setup.sh machine`; stop runner-up with
  `launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/com.github.runner-up.plist`;
  remove headless with its nix-darwin uninstaller; remove Claude Code with
  `rm -rf ~/.local/bin/claude ~/.local/share/claude` and the PATH line it
  added to `~/.zshenv`. To take the key back, delete it by this Mac's name on GitHub's SSH keys page and remove the `github.com` lines from `~/.ssh/known_hosts`. Delete the user in System Settings to remove everything
  it owns.

## Checks

`./scripts/check.sh` is the full run: `bash -n`, shellcheck, a secret scan, a size
check, the script tests in `tests/` and the flake evaluating for an Apple
silicon Mac. It runs on Linux (with zsh) or a Mac and spends no GitHub Actions
minutes.

A script test sees only its stand-ins and the few real tools `tests/lib.sh` lists, never the rest of the computer's PATH.
On a Mac these scripts set up, it therefore starts no real `gh`, `runner-up` or `no-mistakes`, and a missing stand-in fails the same way there as on Linux.

The project follows the owner's baseline setup (`.baseline/profile.json`).
The quick check before a push is `baseline lint .`, which runs shellcheck, ruff, the baseline's secret scan and size check, and its test searches.
Ruff comes from the machine flake's pinned nixpkgs, so the quick check needs Nix.
It refuses any finding not listed in `.baseline-lint-known`.
The no-mistakes gate runs it as its lint and `./scripts/check.sh` as its tests, and never commits fixes.
The whole suite takes about 30 seconds, so every push runs all of it, and there is no separate nightly run.

The size check fails when a code file passes 1,000 lines and warns from 900.
`.baseline-long-files` (path, tab, line count) lists the files over the 900-line warning line when it was written.
A listed file may shrink but never grow, and only a listed file may stay over 1,000 lines.
`scripts/size-check.py`, a standard-library copy of baseline's size check, reads the same list, so `./scripts/check.sh` runs without the baseline program.
Code files are known by their extension (`.sh`, `.nix`, `.py` and other languages), so documents and lock files never count.

What the checks cannot prove (they run on Linux with stand-ins for macOS
commands): that headless, Xcode, Homebrew, launchd and `systemsetup` behave on
the Air as the scripts expect, that Anthropic's installer and macOS's own SSH
and zsh do what the `claude-code` stage expects, and that Rancher Desktop opens
on its first start (macOS may ask for one click) and then makes its `docker` command, that GitHub greets this Mac's SSH key in the `github` stage, that a one-shot login agent started from an SSH session reads gh's sign-in from the keychain (the GitHub sign-in check relies on it), and that SIGTERM closes the real Infinitary window, that `HIDIdleTime` reads the keyboard and mouse idle time as `ioreg` prints it, that `rdctl shutdown` quits Rancher Desktop and its VM, that Rancher opens hidden again on the next job's start, and that the pnpm-built `gh-axi`, `chrome-devtools-axi` and `lavish-axi` build for macOS and that chrome-devtools-axi starts Chrome there (nothing in the checks builds them; they only evaluate the flake), and that Infisical's EU cloud accepts or refuses the nightly's login as the stand-in does (the stand-in prints what Infisical printed for a made-up login), and that the machine stage removes nix-darwin's old `/etc/resolver/ts.net` link, that tailscaled then writes its own file there and that Tailscale's DNS health warning clears (the checks only evaluate the flake). Only a run of `bash setup.sh` on the Air and its
`verify.sh` prove that. The manual workflow `.github/workflows/check.yml` runs
`verify.sh` on a named computer through runner-up.

## Security notes

- No secret is stored in this repository.
  The password lives in memory for one `setup.sh` run.
- The one secret these scripts keep on the Mac is the PraiseLineup nightly's own Infisical login, which you paste in the `projects` stage.
  It is in `~/Library/Application Support/PraiseLineup/nightly/infisical-identity`, readable by the new user alone, where the nightly reads it (PraiseLineup's `docs/SECRETS.md`).
  With the Viewer role it reads the project's values and changes none.
  Delete its client secret in Infisical to stop it.
- FileVault is turned off and auto sign-in is on, so the Mac works after any
  restart; anyone holding the Air can read every account's files on it.
- SSH takes keys only; only the keys in `keys/` and the user's own key get in.
- The Nix Tailscale module's own `/etc/resolver/ts.net` is switched off in `machine/machine.nix`: tailscaled writes its own resolver files, and nix-darwin's link into the Nix store made Tailscale log "path escapes from parent". Tailscale SSH stays off (`tailscale set --ssh=false`). When on, it answers port 22 itself and, in the tailnet's check mode, asks for a browser approval every 12 hours. `verify.sh` fails when it is on or when only this Mac's own key is authorized, so the first mate computer's key must be in `keys/` and `machines/<name>.json` (`sshKeys`; the file is written once, so edit it), then `bash setup.sh machine`. Before turning it off, prove key sign-in to macOS's sshd over the LAN address: `ssh -o BatchMode=yes -o IdentitiesOnly=yes -i <key> <user>@<LAN address> true`.
- This Mac's SSH key, once on your GitHub account, reads and writes every repository the account can reach; any runner-up job running as this user can use it.
- runner-up's host place runs a job as the new user, in its session: jobs can
  reach that user's files and saved passwords. Use it only for jobs you trust.
