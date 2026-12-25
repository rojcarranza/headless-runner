# Where projects live

Every computer keeps projects at `~/Dev/github.com/<owner>/<repo>`, and `DEV_HOME` points at `~/Dev/github.com`.
Scripts clone only through `lib/clone.sh`.
Infinitary's own task working copies stay in Infinitary's folder.

A project script and the `skills` stage clone with `clone_latest`, so running the `projects` or `skills` stage again tries GitHub's newest `main`.
A clone already there on its default branch with no uncommitted changes is fetched and fast-forwarded first.
A clone on another branch, or with uncommitted changes, is left as it is and the stage warns that its checks run that version.
A `main` with commits GitHub's lacks, or a fetch that fails, stops the stage.
