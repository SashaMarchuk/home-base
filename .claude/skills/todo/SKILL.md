---
name: todo
description: Save a TODO for later into the home's queue in one step, without a grilling round. Use when the owner says "add a TODO", "for later", "add to the home repo", "put it on the list for later", "remind me on <date> to ...", or the capture phrase the home section of CLAUDE.md names. For work to plan and start now ("new task", "make an issue", "queue this") use the `task` skill.
---

# todo

A capture is saved first and asked about after. The owner's next message may never come, so everything needed must already be in the issue when you reply.

## The record (the same on every surface)
An open issue in the home's repo with:
- the label `todo`;
- a status label: `status:inbox`, or `status:ready` when its date has already come;
- when the owner gave a date: the first body line `Due: YYYY-MM-DD`.

`scripts/home-due` finds TODOs whose date has come; the orchestrator's queue step and the daily `home-sweep` workflow move them to `status:ready` with `scripts/home-due --apply`. A TODO without a date stays in `status:inbox` and is grilled like any inbox issue (the `task` skill, step 6).

## Steps
1. **Read the request.** Title: the thing to do, at most about 70 characters. Body: the owner's words verbatim, then any link or context he gave; links only, no personal values, no call copies, no raw data. Date: an absolute `YYYY-MM-DD`; turn "tomorrow", "Friday", "in two weeks" into a date from today's local date. No date given: none.
2. **Pick the home, without waiting.** Use the `route` skill's judgement, but do not stop on its question: exactly one home below fits, the TODO goes there (`--repo <its repo>`); this home fits, or two homes fit, or you are unsure, it goes here. Saving never waits for an answer (this overrides route's "open nothing until the answer" for captures only).
3. **Save.** Write the body to `scratch/todo-body.md` with the file tool, then:
   `scripts/home-log new --title "<title>" --body-file scratch/todo-body.md --label todo [--due YYYY-MM-DD] [--repo <repo>]`
   It prints the issue number. Do not claim it (`--start`): a TODO is for later, and the session that captured it does not work it now.
   - Exit 4: the text matched a personal-value or boundary pattern. Remove the value (keep a pointer to where it lives) and save again.
   - Exit 6 or any other failure: say plainly that it was not saved and why, then retry once. Never say "saved" for a failed call.
   - The script prints an existing number when an open issue has exactly this title: say so; that issue is the record.
4. **Read it back.** `gh issue view <n> --repo <repo> --json url,labels,body` and check the label `todo`, a `status:` label and the `Due:` line when a date was given.
5. **Reply in one short message**, in the owner's language: where it was saved (the link), which home, the date or "no date", and what happens next ("goes to the queue on <date>" or "waits in the inbox"). Then, only if something real is unclear, up to two questions with the surface's ask tool, the recommended option first. An answer only edits the issue (`gh issue edit`); no answer changes nothing.
6. When step 2 saved it here although a home below might own it, ask after the save: "move it to <home>?" (recommended option first). On yes: `gh issue transfer <n> <repo>` (it keeps the number history and the link), then read it back there and check the `todo` and `status:` labels (add them with `gh issue edit` when the target lacks them).

## Not this skill
- A task to grill and start now: the `task` skill. A request to work on it now: rule 1 of `CLAUDE.md`.
- A capture of a link's content into the wiki: the `wiki` skill.
