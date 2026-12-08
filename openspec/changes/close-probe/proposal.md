## Why
On 09.12 two session tabs were closed with text in their input box. One held a long unsent draft of the owner, lost for good: the tab was ended by a signal to its process, outside `term.sh`. In the other, `term.sh state` printed `draft` with exit 0, so a chained `state && close` ran; `close` probed the box and judged the text a suggestion, but nothing recorded what the box held. The owner asked for one reliable mechanism in the base: type `x`, read the box back, and know every time whether the box held nothing, a suggestion or a draft (home#188).

## What Changes
- New HOME-520: one box probe for `send`, `close`, `park` and `freeze`. It runs every time, an empty box included: one `x` is typed and the box is read back. Only `x` back: the box was empty or showed a suggestion or placeholder (the first key hides it); one backspace, and the box must be empty again or show that same suggestion. The text plus one `x`: an unsent draft; one backspace, the draft must read back unchanged, and the call refuses with exit 3 and prints `draft: <text>`. The marker not seen, or any other change: no backspace (it could hit real text) and the call refuses as `unsure`. No probe on a dialog, a running turn, vim normal mode or a screen without a box.
- New HOME-521: every probe adds one line to `.local/box-log.jsonl` (verb, tty, session, box, text); a draft's text is also saved in `.local/drafts/`. It never goes to git or to the issue. `close` and `park` print `box=<what it held>` and record it in the registry; `park` also writes `Input box: <what it held>` in its checkpoint.
- New HOME-522: `term.sh state` exits 3 when it prints `draft`, so `state && close` never runs past text in the box. The new `term.sh probe <target>` tells a suggestion from a draft on a tab this home opened, with the same guards.
- New HOME-523: the box reader also reads Codex's box (its last `›` line and the indented lines under it), Codex's lower-case key hints as a dialog, and a Claude Code draft taller than its box (top rule `↑ N more`).
- `term.close_with_draft=refuse` (the only value, as `term.freeze.drafts=skip`): no path closes, parks or freezes a tab with a draft.

## Impact
- `scripts/term/term.sh`, `scripts/term/freeze.sh`, `scripts/tests/term.test.sh` with real screen fixtures in `scripts/tests/fixtures/box/`, `templates/home.config`, the `orchestrate` skill.
- `CLOSED` and `PARKED` lines get a last field `box=...`; readers of the first fields are unaffected.
