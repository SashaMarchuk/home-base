## Why
An owner request of 02.12: orchestrators must be able to close the sessions they may close (finished, or parked with the question recorded) without a Yes/No prompt, and safely.

What really happened (checked in the session transcript, Claude Code 2.1):
- The orchestrator ran in `bypassPermissions` mode. The Yes/No dialog came from the home's own `bash-guard`: it answers "ask" for a `kill` of a PID this session did not start ("this session did not start PID …").
- The orchestrator had to send that `kill` because its workers ran in detached tmux sessions (`tmux new-session -d … claude --session-id …`). `term.sh` drove iTerm2 tabs only, so `close` and `park` could not reach those sessions, and the registry did not know them.
- Orchestrators run workers in tmux when the owner is away: on 02.12 every worker of three homes ran in a tmux pane.
- `bash-guard` also read heredoc text as commands: a brief written with `cat > brief.md <<'EOF'` that has a line starting with the word kill was blocked.

## What Changes
- New HOME-496: a tmux pane is a tab. `term.sh open --tmux` starts the session in a detached tmux session named `<home folder>-<issue>` (a suffix when the name is in use), records it in the registry like any tab and changes no focus. `screen`, `state`, `send`, `park`, `close`, `finished` and `survey` work on a pane, addressed by its tty; every tmux call names the pane by its id and first checks that the pane is still on the recorded tty. The title next to an id is the tmux session name (the name the owner attaches to).
- New HOME-497: `close` and `park` refuse the session that runs the call (found by the process walk or by `CLAUDE_CODE_SESSION_ID` / `CODEX_THREAD_ID`): an orchestrator never closes or parks itself. Before, only `finished` kept it.
- New HOME-498: after `close` or `park` has seen the session's process exit, it sends TERM to the session's own helpers that are still running: the processes below the session that match `term.helpers_re` (default `playwright|mcp|modelcontextprotocol`), and everything below them (the browser of a Playwright MCP server). The list is taken before the exit; a helper is signalled by exact PID and only while its command line is the same. The session's own process is still never signalled (HOME-062 is changed to say so). `term.helpers_re=` (empty) turns it off.
- New HOME-499: `templates/settings.json` allows `scripts/term/term.sh close` and `park` with no permission prompt (for tabs not in bypass mode) and keeps `--adopt` (the owner's own tab) asked. A home takes it by hand at base update, or leaves it out.
- New HOME-500: `bash-guard` skips the body of a heredoc fed to a text-only command (cat, tee, home-log, pbcopy, wc, jq, grep, head, tail, sort, `git commit`/`tag`, `gh issue`/`pr`/`api`/`release`/`gist`/`label`) when its delimiter is quoted and parsed exactly. A bare delimiter, a heredoc fed to anything else or inside a `$(…)` that runs, a line that pipes the text on, or anything the guard cannot parse: the whole command is read as before.
- The orchestrate skill: close and park only through `term.sh`, never with a raw kill or `tmux kill-session`; start a worker that must run while the owner is away with `term.sh open --tmux`.

## Impact
- `scripts/term/term.sh` (real backend: `tmux_*`, `be_screen`, `be_type`, `be_key`, `be_open`, `be_tabs`, `be_titles`, new `be_ps_tree`, `be_tmux_name`; `open --tmux`, `not_caller`, `session_helpers`, `stop_helpers`, `exit_session`), the fake backend, `scripts/tests/term.test.sh`.
- `scripts/hooks/bash-guard`, `scripts/tests/run.sh`.
- `templates/settings.json`: base-update prints "templates/settings.json changed"; apply the `permissions` block by hand (keep `enabledPlugins`), or leave it out to keep the prompt.
- New key `term.helpers_re` (.local/config or home.config). No new dependency: tmux is used only when it is installed.
