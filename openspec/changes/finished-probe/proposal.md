## Why
On 10.12 `term.sh finished` reported a finished tab as `unsure:box`. Its box held only a Claude Code suggestion: `term.sh probe` said `box=suggestion`, and `close` then worked. Watchers act only on `closable`, so such tabs were never closed, and the owner wants finished sessions closed reliably (home#195).

## What Changes
- New HOME-525: `term.sh finished --probe` runs the box probe (rule 19) on a tab whose only doubt is text in its box. Empty or suggestion gives `closable`, a draft `keep:draft`; any other result stays `unsure:box`. Without `--probe`, `finished` stays read only.
- The orchestrate skill runs `finished --probe`.

## Impact
- `scripts/term/term.sh` (`cmd_finished`), the orchestrate skill, tests in `term.test.sh`.
