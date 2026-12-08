## Why
After the box probe (HOME-520), a Codex box reads as a box, so `send`, `close` and `park` can type into a Codex tab. That Codex draws no busy marker on screen while a turn streams (checked live), so a running Codex turn looked idle and could get `/quit` or a message typed into it. `park` with a dialog open also ended the session after the Esc without probing the box under the dialog (home#188, independent review).

## What Changes
- New HOME-524: on a Codex tab the probe reads the thread's rollout log (`$CODEX_HOME/sessions/**/rollout-*-<thread id>.jsonl`): the last of `task_started`, `task_complete` and `turn_aborted`. `task_started` last = a turn is running: nothing is typed. A log that cannot be found or read also refuses.
- HOME-520 extended: `park` with a dialog open cancels it with one Esc, waits until a box is drawn, then probes it; a draft under the dialog keeps the session (the issue already holds the park checkpoint). The result is `box=dialog+<result>`.
- The Codex dialog hint (`enter select · esc back`) matches only as a whole line, so prose with "enter" and "esc" is no dialog.

## Impact
- `scripts/term/term.sh` (`be_codex_turn`, `box_probe`, `cmd_park`, `wait_quiet`, `has_dialog`), the fake backend (`codex-turn/<id>`), tests in `term.test.sh` and `sessions.test.sh`.
- Live check: a Codex test tab read `busy` during a turn and `idle` after it; the probe refused during the turn and returned `suggestion` after it.
