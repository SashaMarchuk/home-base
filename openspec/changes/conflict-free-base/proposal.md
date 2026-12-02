## Why
The owner's words (02.12): «Я очікую що він розробляється та оновлюється так, що він зливається у мої і без конфліктів. А якщо і є конфлікти, то вони резолвляться. Таким чином хтос паралельно може використовувати home-base та так само оновлюватись тощо. І це максимально агностична річ. А будь які захцянки йдуть як рекомендація, щоб не ламати людям флов.» (Gloss: the base must merge into his homes without conflicts, and conflicts that do occur get resolved; anyone can use and update the base in parallel; it is as agnostic as possible; every personal preference is a recommendation, so people's flow does not break.)

The audit of 02.12 (home#130) found: `scripts/base-update` overwrote every base-owned file, so a second user's edits were removed even when they would have applied cleanly; twelve habits of one owner's way of working were written as hard rules for every home; and every two parallel base changes conflicted on `VERSION` and `CHANGELOG.md`. Decisions 1A, 2A, 3A and 4A of home#132 settle each.

## What Changes
- 1A, HOME-499: `scripts/base-update` merges the home's edits to base-owned files into the release (three-way). A clean merge is committed; a conflict leaves the release in the commit and the merge with markers in the working tree, exit 4. The `base-update` skill resolves conflicts and asks the owner only about a hard one. `scripts/checks/run` fails on a left marker. HOME-051, HOME-127 and HOME-054 change to match.
- 2A, HOME-501: `recommendations.md` lists 12 habits; each is marked `[rec: <id>]` where it is written and applies only while on (`rec.<id>`, else `rec.default`, else on). The safety and record rules stay hard. Session-start names the ones that are off.
- 3A, HOME-502: `configure` asks a new home which habits it wants and writes `rec.default=off` plus `rec.<id>=on` per pick.
- 4A, HOME-500: each change writes `release/notes/<branch>.md`; `release/assemble` makes the version and the changelog section at release time. HOME-476 changes to match.
- Test fixtures use neutral names (audit 1b).

## Impact
- `scripts/base-update`, `scripts/checks/run`, `scripts/lib/config`, `scripts/hooks/session-start`, `scripts/configure`, `templates/home.config`, `templates/answers.example`, `CLAUDE.md` base block (rules 10, 13, 14, 16, 18, 19 and a Recommendations section; numbers kept), the skills `base-update`, `configure`, `orchestrate`, `status`, new `recommendations.md` (flows), new `release/` (base-only), `base.manifest`, `base-checks.yml`, README.
- Existing homes: no key to add and no behaviour change; every habit stays on. The merge runs from the update after the one that brings it, or at once with the release's own command (README).
