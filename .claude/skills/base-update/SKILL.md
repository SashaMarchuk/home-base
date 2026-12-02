---
name: base-update
description: Take a base release into this home, or roll the last one back. Use when session-start or home-sweep says "base-ahead", or the owner says "update from base", "pull the base", "sync with base", "update to <version>", "roll back the base update".
---

# base-update

The base ships releases (tags `vX.Y.Z`, notes in its `CHANGELOG.md`). `VERSION` says which release this home is on. `scripts/base-update` is the one way to move: people run it by hand, this skill runs the same command. The base owns the paths `base.manifest` lists and the base block of `CLAUDE.md`; this home owns everything else. An edit this home made to a base-owned file is merged into each release and kept; only a conflict needs a decision.

1. `scripts/base-update --dry-run` (add the version the owner named, if any, older ones too; with none it takes `base.pin` from `home.config`, else the newest release). Read what it prints.
   - Exit 1 (uncommitted changes, an untracked file in the way, broken `CLAUDE.md` markers, an unknown version): fix what it names when it is this session's own change; otherwise open one owner issue (`scripts/home-log new --title "base-update needs the owner" --body-file <file> --label <labels.needs_owner>`) with its words, and stop.
   - Exit 2 (a malformed version such as `banana`): ask the owner which version was meant.
   - Exit 3 (the base cannot be reached): say so in one line and stop. Nothing changed.
2. `scripts/base-update` with the same arguments. It commits once and never pushes. Exit 0 with no "could not be merged" list: go to step 4; with one: step 3, its last bullet. Exit 4: the commit holds the release, and the files it lists under `CONFLICT` hold, uncommitted, the merge with markers (`<<<<<<< release vB`, `||||||| base vA`, `=======`, `>>>>>>> this home`). Files listed under `HELD` are guard or commit-hook files whose edit merged cleanly; they are never kept without the owner: ask as for a hard conflict below.
3. Resolve each conflict file, and handle every edit listed as "could not be merged" (with exit 0 or 4):
   - Read the three parts and keep both changes where they fit: the release's change and this home's edit. Then `git add <file>` and commit (`base-update: keep this home's edits on vB`).
   - A hard conflict goes to the owner through the ask tool (owner away: `scripts/home-log checkpoint <n> --park --question "<question>"`), with the two versions side by side and the recommended one first: the two changes contradict each other (one must lose), or the file is a guard or a safety rule (`scripts/hooks/`, `scripts/lib/sensitive-patterns`, `.githooks/`, the Hard rules of the `CLAUDE.md` base block). Until the answer, leave the file as the release has it: `git checkout HEAD -- <file>`.
   - When the release removes a file this home edited, or the edit is in a binary file or a link (listed as "could not be merged"): the release is committed and the copy of the edits is in `.local/base-update/<name>.patch`. Write `scratch/base-sync.md` with those paths, the release and the patch in a fenced block, then `scripts/home-log new --title "base-sync: home edits to base files" --body-file scratch/base-sync.md --label base-sync`. The issue says where each edit belongs: a rule in the home section of `CLAUDE.md`, a setting in `home.config` or `.local/config`, a script in `tools/`, a skill in `.claude/skills/<own name>/`, a fix the base needs in the base.
4. `scripts/checks/run` (it fails on a conflict marker left in a file), then `git push origin`. If it printed `templates/settings.json changed`, apply the changed hook lines to `.claude/settings.json` by hand (keep `enabledPlugins`).
5. Roll back only when the owner asks or the checks fail after the update: `scripts/base-update --rollback`, then step 4. It makes a new commit; it never resets or force-pushes. It refuses while a conflict file is uncommitted.
6. Report one line: `vA -> vB` (or rolled back to vA) / edits kept, conflicts resolved, or the owner's question / base-sync issue #n / owner issue #n.
