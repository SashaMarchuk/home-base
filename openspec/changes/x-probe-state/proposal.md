## Why
On 10.12 an orchestrator asked the owner whether to erase «перелогінь обидва акаунти» from a worker tab's input box. It took the text for his unsent draft. The text was a dim suggestion from Claude Code. `term.sh state` printed `draft` for any text in the box, and the session acted on that word without the box probe (one `x` typed and read back). The owner asked for a reliable fix in every home and on every terminal (home#195).

## What Changes
- HOME-522 changed: `term.sh state` prints `text`, never `draft`, for text in the box. It still exits 3, and it tells on stderr to run `term.sh probe <tty>`. The word `draft` now comes only from the probe.
- `term.sh probe` prints `box=unsure` on every refusal, also for a live tab outside the registry, so a session always has a result to quote.
- `freeze` keeps a tab with an unproven box as `kept:unsure` (was `kept:draft`), and retries it like a draft.
- Rule 10 and the orchestrate skill: box text is unproven until the probe prints `box=draft`. Before that, no question to the owner, no erase. `box=unsure` or a tab `term.sh` cannot reach (only iTerm2 tabs and tmux panes): leave the box and call it unproven text. On tmux, `capture-pane -e` shows dim text (a suggestion).

## Impact
- `scripts/term/term.sh` (`state_of`, `cmd_state`, `cmd_probe`), `scripts/term/freeze.sh`, `scripts/term/recover.sh` (regroup prints `SKIP <tty>: text`), `CLAUDE.md` rule 10, the orchestrate skill, tests in `term.test.sh` and `sessions.test.sh`.
- A home script that compared `state` output with `draft` must compare with `text`. None was found in the three homes.
