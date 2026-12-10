## Why
After the reboot of 11.12 the terminal windows had no names, and resumed tabs showed "Chat" instead of their session's name. The orchestrator named the windows by hand. The owner wants every session open to name its window and tab right, in any home that launches sessions in terminal tabs, without a daemon (home#214).

## What Changes
- New HOME-535: each launch through `term.sh` (open, resume, reopen, thaw) names the window it placed the tab in after the tab's place (a role's window by its own name, a group by `term.group.<g>.title`), and fixes a window whose name is wrong. A tab placed in the current window (no groups) leaves the window's name alone.
- New HOME-536: the tab shows the session's name. A detached one-shot check (`iterm-name.py --wait`, up to `TERM_SH_NAME_WAIT` seconds, default 60) waits for the agent to show the name it got with `--name`, and sets the tab's title only when it does not (a set title hides the agent's status mark).
- New HOME-537: a group with no title gets one from a namer once (`term.name_window`, default `scripts/term/name-window`: the cheapest model of `launch.command`, Claude Code `haiku`, Codex only with `term.name_model`), kept in `.local/window-titles.json`; no answer: the key with a capital.
- New HOME-538: `term.sh names [--dry-run]` checks and fixes the names of this home's live tabs and of each window that holds tabs of one place only; `regroup` runs it after its moves.
- New HOME-539: `adopt` keeps a Claude Code tab's own title as its name (never a generic one such as "Chat"), so `reopen` passes it with `--name`.
- Changed: `survey --json` reports a title set on the tab as the tab's title. `term.names=off` turns all naming off; tmux panes are never named; without `term.iterm_python` a launch notes that nothing was named.

## Impact
- `scripts/term/iterm-name.py` and `scripts/term/name-window` (new), `scripts/term/term.sh`, `scripts/term/sessions.sh`, `scripts/term/recover.sh`, the fake backend and `recover.test.sh`, `templates/home.config`, the orchestrate skill.
- Nothing to do by hand. A home sets `term.group.<g>.title` per group in `.local/config` (the same title for the same group in every home that shares windows).
