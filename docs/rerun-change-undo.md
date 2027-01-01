# Running it again, changing it, undoing it

- Run `bash setup.sh` again any time; every stage is safe to repeat.
  A second Mac needs no code change: sign in there as its own administrator and run it.
- A Mac set up before a stage was added (such as `claude-code`) gets it with `git pull` in its clone, then `bash setup.sh`: only the stages not done yet run.
- A change to `machine/`, such as a tool added (gh-axi, chrome-devtools-axi, lavish-axi, infisical, node, go, golangci-lint, Java) or a version moved, reaches a Mac with `git pull` in its clone, then `bash setup.sh`.
  The `machine` stage keeps a copy of the `machine/` it applied, in `~/.headless-runner/config/<name>/`, and the name of the checkout it took it from, also when the stage then stopped before it was done.
  When this checkout's `machine/` differs from that copy and came from this checkout last, `setup.sh` names the changed files and runs the stage again.
  When it came from another copy, `setup.sh` stops before asking for the password and says so, because this copy may be the older one: `bash setup.sh machine` applies the copy you are in.
  On a Mac set up as above, the stage first ran from the download, before the `runner-up` stage made the clone, so the first `machine/` change pulled into the clone stops once this way.
  So does the first one on a Mac whose `machine` stage ran before markers named their checkout, or stopped before it was done under an earlier `setup.sh`, and any run after a stage that stopped halfway through copying `machine/`.
  After `bash setup.sh machine` in the clone, later changes apply by themselves.
- A Mac whose `machine` stage first ran before pull request #38 can still show `openat ts.net: path escapes from parent` in `tailscale status` after a later run removed the link that caused it.
  tailscaled (seen with 1.104.5) keeps that old error in memory until its DNS settings change or it restarts; rewriting the file does not clear it.
  `tailscale set --accept-dns=false; tailscale set --accept-dns=true` clears it without a restart: connections stay up, and Tailscale names stop resolving only for the moment between the two.
- A change to another stage that is already done reaches it with `git pull`, then that stage by name: `bash setup.sh STAGE`.
  `./verify.sh` fails a Claude Code older than the minimum in `pins.env`; `bash setup.sh claude-code` updates it.
- `machines/<name>.json` holds one computer's public settings (user, host name, public SSH keys, auto sign-in).
  Edit it, then `bash setup.sh machine`; `bash setup.sh` alone does not look for a settings edit.
  The checkout that first runs the `machine` stage makes it, the `runner-up` stage copies it to the clone, and `.gitignore` keeps it out of git, as it does `keys/*.pub`.
  A checkout without it (a fresh download on a Mac already set up, or another working copy) reapplies the settings the `machine` stage last applied, `~/.headless-runner/config/<name>/settings.json`, instead of making a new file.
  A new file would hold only this Mac's own key and that checkout's `keys/`, and key-only SSH would turn every other computer away.
  Wherever the settings come from, the stage stops before it applies any that would do that (see [Security notes](security.md)).

## Undoing it

- Undo the `dod` stage: delete `~/.config/mise/conf.d/headless-runner.toml`, run `mise implode`, which removes mise's downloaded tools, then `brew uninstall mise`. The roj clone stays.
- Undo the idle sweep: `launchctl bootout gui/$(id -u)/com.headless-runner.idle-sweep`, then delete `~/Library/LaunchAgents/com.headless-runner.idle-sweep.plist`.
- Undo the rest:
  - Turn off auto sign-in in `machines/<name>.json` (`"autoLogin": false`) and run `bash setup.sh machine`.
  - Stop runner-up with `launchctl bootout gui/$(id -u) ~/Library/LaunchAgents/com.github.runner-up.plist`.
  - Remove headless with its nix-darwin uninstaller.
  - Remove Claude Code with `rm -rf ~/.local/bin/claude ~/.local/share/claude` and the PATH line it added to `~/.zshenv`.
  - Take `~/.cargo/bin` off PATH by deleting the line the `cargo-path` stage added to `~/.zshenv`.
  - To take the key back, delete it by this Mac's name on GitHub's SSH keys page and remove the `github.com` lines from `~/.ssh/known_hosts`.
  - Remove the skill and the command with `rm ~/.claude/skills/new-project ~/.agents/skills/new-project ~/.claude/commands/firstmate.md` (links only; the clone stays).
  - Delete the user in System Settings to remove everything it owns.
