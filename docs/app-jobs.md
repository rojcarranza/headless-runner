# Running an app's own GitHub Actions jobs here

runner-up serves only this repository until you add another.
To let an app's workflows run on this Mac:

1. Add the app's `owner/repo` to `github.repos` in `~/Library/Application Support/runner-up/config.json` (a running runner-up applies the edit).
2. Ask for this Mac in the workflow with `runs-on: <the computer's name>`, which is the new user's short name and runner-up's pool.
3. Check it with `runner-up check-config`.

Each job runs as the new user, in its session (see [Security notes](security.md)).
