## Why
Three follow-ups of close-on-read (home#196, home#213):
1. Claude Code asks at `/exit` when the session holds background work ("Background work is running": scheduled tasks, shells, monitors; options "Exit and stop tasks", "Move to background and exit", "Stay"). `close` typed `/exit`, then waited for a process that never ended, and left that dialog open. A session with crons could not be closed, and freeze reported it as lingering.
2. Codex 0.175 and later run hooks in a background app-server with no tab, so session-start never writes `.local/codex-threads/<tty>`. Park, close and survey then had no thread id for a Codex tab; only autoclose found one.
3. A passive artifact monitor ("live updates for artifact ...") counted as background work, so a finished tab that had published an artifact stayed open after the owner's read answer.

## What Changes
- New HOME-545: after its own `/exit`, `close` reads Claude Code's background-work dialog and answers it by the number of its labelled row. "Exit and stop tasks" only with `--stop-tasks`, or when every listed item matches `term.close.pass_work` (default: a passive artifact monitor). Otherwise "Stay", exit 3, the items named. "Move to background" is never picked. A Claude Code footer that counts "background tasks" no longer refuses before `/exit`: the dialog lists the work and decides. The older "N shells" footer still refuses before anything is typed. Freeze picks "Stay" too and lists the tab as `kept:background`: seen live, a session resumed after "Exit and stop tasks" has no crons, so stopping them would lose them for good.
- New HOME-546: the close-signal Stop hook ignores items that match `term.close.pass_work`; any other task or cron still keeps the tab. autoclose never passes `--stop-tasks`.
- New HOME-547: a Codex tab with no thread record gets one when exactly one unarchived CLI thread in the process's folder has its title shown on that tab, and no other Codex tab in that folder shows it. autoclose writes its record through the same function.

## Impact
- `scripts/term/term.sh` (close, exit_session, exit_work, autoclose), `scripts/term/freeze.sh`, `scripts/term/sessions.sh` (codex_thread), `scripts/hooks/close-signal`, `templates/home.config`, the fake backend and tests (`term.test.sh`, `sessions.test.sh`, `run.sh`).
- Seen live on Claude Code 2.1.345: the dialog text, its rows, and digit keys picking a row. The Codex fallback is covered by fakes only; no Codex tab was run (Codex is paused until 17.12).
