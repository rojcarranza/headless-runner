# Security notes

- No secret is stored in this repository.
  The password lives in memory for one `setup.sh` run.
- The one secret these scripts keep on the Mac is the PraiseLineup nightly's own Infisical login, which you paste in the `projects` stage.
  It is in `~/Library/Application Support/PraiseLineup/nightly/infisical-identity`, readable by the new user alone, where the nightly reads it (PraiseLineup's `docs/SECRETS.md`).
  With the Viewer role it reads the project's values and changes none.
  Delete its client secret in Infisical to stop it.
- FileVault is turned off and auto sign-in is on, so the Mac works after any restart; anyone holding the Air can read every account's files on it.
- SSH takes keys only; only the keys in `keys/` and the user's own key get in.
- The Nix Tailscale module's own `/etc/resolver/ts.net` is switched off in `machine/machine.nix`: tailscaled writes its own resolver files, and nix-darwin's link into the Nix store made Tailscale log "path escapes from parent".
- Tailscale SSH stays off (`tailscale set --ssh=false`).
  When on, it answers port 22 itself and, in the tailnet's check mode, asks for a browser approval every 12 hours.
  `verify.sh` fails when it is on or when only this Mac's own key is authorized, so the first mate computer's key must be in `keys/` and `machines/<name>.json` (`sshKeys`; the file is written once, so edit it), then `bash setup.sh machine`.
  Before turning it off, prove key sign-in to macOS's sshd over the LAN address: `ssh -o BatchMode=yes -o IdentitiesOnly=yes -i <key> <user>@<LAN address> true`.
- This Mac's SSH key, once on your GitHub account, reads and writes every repository the account can reach; any runner-up job running as this user can use it.
- runner-up's host place runs a job as the new user, in its session: jobs can reach that user's files and saved passwords.
  Use it only for jobs you trust.
