## Why
A home grows parts inside its domain (a shop, a client, a project). Today every task of a home sits in one flat queue, so the owner cannot see or route work by part. The base must stay a minimum that does not push a home towards any tool, channel or structure: it gives only a folder per part, one sentence that says what the part is, a label on its tasks and a status grouped by it. A home keeps everything else of a part (people, channels, checklists, kinds) in its own template.

## What Changes
- An optional committed key `units.dir=<folder inside the home>`. With no line nothing changes.
- `scripts/unit new <slug> [--from <folder>]` makes `<units.dir>/<slug>/` with `UNIT.md` (one sentence); `--from` copies a folder of the home's own as the start. `scripts/unit list` prints each unit with its sentence. The base reads nothing else in a unit's folder.
- `scripts/home-log new --unit <slug>` labels the task `unit:<slug>` and makes that label in the repo when it is missing.
- `scripts/home-status --by-unit` groups each home's open issues by their unit labels.
- The `route` skill picks the unit of a request that stays in this home from the `UNIT.md` sentences: one fit is that unit, none is no unit, two or more are one question.

Not in the base: participants, channels, messengers, checklists, kinds of unit.

## Impact
- New `scripts/unit`; `scripts/home-log`, `scripts/home-status`, their tests; the `route` and `status` skills; `templates/home.config` (a commented key); the base block of `CLAUDE.md` (where things live); README.
