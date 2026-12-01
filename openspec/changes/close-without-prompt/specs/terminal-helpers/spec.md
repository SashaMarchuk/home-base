## ADDED Requirements

### Requirement: HOME-496 A tmux pane is a tab
`term.sh open --tmux` SHALL start the session in a new detached tmux session named `<home folder>-<issue>` (`-worker` without an issue; `-2`, `-3`, … when the name is in use), record it in the registry like any tab and change no focus. Every verb that takes a target SHALL work on a tmux pane addressed by its tty, and every tmux call SHALL name the pane by its pane id and first check that the pane is still on the recorded tty. The title of a pane SHALL be its tmux session name.

#### Scenario: Open a worker in tmux
- **WHEN** `term.sh open <dir> --issue 12 --tmux` runs in the home `home`
- **THEN** a detached tmux session `home-12` runs the session, the registry entry names its pane, and no tab takes the focus

#### Scenario: Close a finished session in a pane
- **WHEN** the issue of a session in a tmux pane has the final comment of its run, and `term.sh close <its tty>` runs
- **THEN** `/exit` is typed into the pane, the process is gone, then the pane's shell exits and the pane closes

#### Scenario: Resume a parked tmux worker
- **WHEN** a session opened with `--tmux` is parked and later resumed, thawed or reopened
- **THEN** it starts in a new detached tmux session, not in a terminal window, with a clean login environment

#### Scenario: A pane that moved
- **WHEN** the recorded pane id no longer runs on the recorded tty
- **THEN** the verb finds no live tab and nothing is typed

### Requirement: HOME-497 Never the calling session, never from a worker
`term.sh close` and `term.sh park` SHALL exit 3 with nothing typed and nothing recorded when the target tab runs the session that called them, or when the calling session is an open worker in this home's registry or in that of a related home (`homes.<name>.path`; a registry that cannot be read refuses too), the calling session found by the first agent process above the call or by `CLAUDE_CODE_SESSION_ID` / `CODEX_THREAD_ID`.

#### Scenario: An orchestrator closes itself
- **WHEN** an orchestrator runs `term.sh close <its own tty>`
- **THEN** close exits 3 and the session keeps running

#### Scenario: A worker closes a sibling
- **WHEN** a worker that `term.sh open` started runs `term.sh close` or `park` on another session
- **THEN** it exits 3, nothing is typed and nothing is written to the issue

### Requirement: HOME-498 The session's helpers go with it
After `close` or `park` has seen the session's process exit, `term.sh` SHALL send TERM to each helper of that session that still runs: a process below the session whose command, or the command of a process between it and the session, matches `term.helpers_re` (extended regex, case-insensitive; default `playwright|mcp|modelcontextprotocol`; empty turns it off). The list SHALL be taken before the exit command is typed; a helper SHALL be signalled by its exact PID and only while its command line is the same as in the list. Nothing is signalled when close or park refuses.

#### Scenario: A Playwright MCP server and its browser
- **WHEN** a finished session with a Playwright MCP server and its browser below it is closed
- **THEN** both get TERM, a process of the session that is no helper and a helper of another session keep running

#### Scenario: A refused close
- **WHEN** close refuses (a draft, a dialog, an unfinished issue)
- **THEN** no helper is signalled

### Requirement: HOME-499 Close and park without a permission prompt
`templates/settings.json` SHALL allow `scripts/term/term.sh close` and `scripts/term/term.sh park` with no permission prompt and SHALL keep a `close` or `park` with `--adopt` asked; no other command is added to the allow-list.

#### Scenario: A tab not in bypass mode
- **WHEN** an orchestrator in default permission mode runs `scripts/term/term.sh close ttys012 --issue 7`, also after `cd <home> &&`
- **THEN** Claude Code runs it with no prompt; `term.sh close ttys012 --adopt` and `term.sh close ttys012; <another command>` still ask

## MODIFIED Requirements

### Requirement: HOME-062 No force-close
`term.sh` SHALL end a session only by typing its exit command, never signal a session's process, signal only the session's own helpers after the session has exited (HOME-498), and write files only under `.local/`.

#### Scenario: Lingering session
- **WHEN** a session's process does not exit after `/exit`
- **THEN** close exits 5, no process is signalled and the tab is left as it is
