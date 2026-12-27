# Vision

Status: approved 2026-12-27
Size: small
Joined: 2026-12-27

Scripts that turn a spare Mac into a work computer for Infinitary tasks and iOS CI with one command.
The [README](README.md) says how to run them.

## Done when

- [ ] `bash setup.sh` sets up an Apple silicon Mac, stopping only where a person must sign in or act at the screen.
- [ ] Running `bash setup.sh` again skips the finished stages, except a `machine` stage whose `machine/` folder changed.
- [ ] `./verify.sh` reads every setting back and changes nothing.

## Rules to prove

| Rule | In plain words | Tool | Covers |
|---|---|---|---|
| R1 | Setting up never turns password sign-in over SSH off unless another computer's key can get in. | Lean | `setup.sh`, `stages/account.sh`, `stages/machine.sh`, `lib/config.sh`, `lib/way-in.sh`, `lib/common.sh`, `machine/machine.nix` |
| R2 | The idle sweep closes only an Infinitary window, never the work, and only when another account is at the screen or the keyboard and mouse have been idle 60 minutes. | Lean | `idle-sweep.sh`, `lib/window.sh`, `lib/common.sh` |
| R3 | The idle sweep stops Rancher Desktop's VM only after three idle checks in a row and one more idle reading. | TLA+ | `idle-sweep.sh`, `lib/common.sh` |
| R4 | Running setup without naming a stage applies a changed `machine/` folder only from the copy that applied it last. | Lean | `setup.sh`, `stages/machine.sh`, `lib/config.sh`, `lib/common.sh` |
| R5 | Bringing a project clone up to date never loses local work: a clone on another branch or with uncommitted changes is left as it is, and `main` only fast-forwards. | Lean | `lib/clone.sh`, `lib/common.sh` |
| R6 | The `skills` stage never replaces something else found where it makes a link. | Lean | `stages/skills.sh` |
| R7 | The account password stays in memory for one run: it is never written to a file or put on a command line. | Lean | `setup.sh`, `lib/common.sh`, `lib/config.sh`, `lib/way-in.sh`, `stages/account.sh`, `stages/machine.sh`, `stages/xcode.sh`, `stages/restart.sh` |
| R8 | The nightly's Infisical login never goes on a command line or into output, and only the Mac's own user can read its file. | Lean | `lib/infisical.sh`, `projects/praiselineup.sh`, `verify.sh` |

## Pieces

| Done | # | Piece | Needs | Rules | Check | Done when |
|---|---|---|---|---|---|---|
| [x] | 1 | The code as it was | - | none | `./scripts/check.sh` | it joined |
| [x] | 2 | Prove R1 | 1 | R1 | `sh scripts/proofs.sh R1` | the check passes |
| [ ] | 3 | Prove R2 | 1 | R2 | `sh scripts/proofs.sh R2` | the check passes |
| [ ] | 4 | Prove R3 | 1 | R3 | `sh scripts/proofs.sh R3` | the check passes |
| [x] | 5 | Prove R4 | 1 | R4 | `sh scripts/proofs.sh R4` | the check passes |
| [ ] | 6 | Prove R5 | 1 | R5 | `sh scripts/proofs.sh R5` | the check passes |
| [ ] | 7 | Prove R6 | 1 | R6 | `sh scripts/proofs.sh R6` | the check passes |
| [x] | 8 | Prove R7 | 1 | R7 | `sh scripts/proofs.sh R7` | the check passes |
| [ ] | 9 | Prove R8 | 1 | R8 | `sh scripts/proofs.sh R8` | the check passes |
