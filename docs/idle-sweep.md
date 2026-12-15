# What runs by itself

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

To undo it: `launchctl bootout gui/$(id -u)/com.headless-runner.idle-sweep`, then delete `~/Library/LaunchAgents/com.headless-runner.idle-sweep.plist`.
