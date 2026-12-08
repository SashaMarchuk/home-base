## Why
An owner thinks of things to do later at any moment and on any surface (a home session, a chat assistant on the phone). Today the only path is the `task` skill, which grills before it saves, and nothing brings a dated item back when its date comes. A capture must be saved at once, be visible in the queue, and come back on its date without anyone remembering it.

## What Changes
- A `todo` skill: save first (route without waiting, `scripts/home-log new --label todo [--due YYYY-MM-DD]`), read it back, reply with the link; questions only after the save.
- `scripts/home-log new --due YYYY-MM-DD` writes the first body line `Due: YYYY-MM-DD`; a date of today or earlier opens the issue as `status:ready`.
- `scripts/home-due [--apply]` lists TODOs whose date has come, `todo` issues with no status label and unreadable dates; `--apply` moves the due ones to `status:ready` and gives a status-less `todo` issue one. No comment, safe to repeat.
- Session start prints the due list (report only, its own short time limit, before the sweep). The orchestrate queue step and the daily `home-sweep` workflow run `--apply`.
- `scripts/labels` makes the label `todo`. The `task` skill no longer triggers on "remember to do X".

The record is plain: any writer that can open an issue with the label `todo` and a `Due:` line (a chat assistant, a phone app) makes a valid capture. No new status label.

## Impact
- New `scripts/home-due`, `.claude/skills/todo/`; `scripts/home-log`, `scripts/labels`, `scripts/hooks/session-start`, `.github/workflows/home-sweep.yml`; the `orchestrate` and `task` skills; `base.manifest`; the base block of `CLAUDE.md`; README; tests.
