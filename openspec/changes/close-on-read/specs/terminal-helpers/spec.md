## ADDED Requirements

### Requirement: HOME-530 The owner's read answer marks a finished session
The close-signal hook SHALL mark a session only when the owner's answer is exactly the read word (`term.read_word`, by default «Прочитав» for `lang.owner=uk`, else "Read it") as the only answer with no note, or a prompt that is exactly that word, and the session's run has a final record (`.local/finished/<run>`) written at or after its last prompt; any other prompt SHALL drop the mark. At the next Stop the mark SHALL be used up, and a closer SHALL start only when the turn has no background task and no cron. The hook SHALL never block a session and SHALL take the session id from its input only.

#### Scenario: A read answer in the middle of a task
- **WHEN** the owner picks «Прочитав» before the run's final record exists
- **THEN** no mark is written and no closer starts

#### Scenario: A new prompt after the read answer
- **WHEN** the owner types another task after «Прочитав»
- **THEN** the mark is dropped and the tab stays

### Requirement: HOME-531 finish records the time of the final record
`home-log finish` (final or review, not release) SHALL write `repo`, `issue` and `at` (epoch seconds) to `.local/finished/<run>`.

#### Scenario: A finished run
- **WHEN** a run finishes its issue
- **THEN** `.local/finished/<run>` names that repo and issue and the time

### Requirement: HOME-532 autoclose closes only through close
`term.sh autoclose` SHALL refuse inside a session (exit 3), without the run's final record (exit 3) and while another closer holds the session's lock (exit 3); it SHALL close only when the tab on that tty still runs that process holding that session id, and only by running `term.sh close` with all its checks and the box probe, adding `--adopt` only for a tab this home did not open while `term.close_on_read.owner_tabs` is on. It SHALL wait for a running turn at most one minute and never interrupt it, and SHALL log each result with the seconds since the read answer.

#### Scenario: A real draft
- **WHEN** the box of the answered tab holds an unsent draft
- **THEN** autoclose keeps the tab and the draft is unchanged

#### Scenario: A Codex tab
- **WHEN** the hook ran in Codex's app-server with no tab and two Codex tabs in that folder show the thread's name and the turn's last reply, or the only such tab is recorded for another thread
- **THEN** autoclose keeps them and types nothing

#### Scenario: A new prompt during the grace time
- **WHEN** the owner sends another prompt after the read answer, before the closer acts
- **THEN** autoclose keeps the tab

#### Scenario: The process holds another session
- **WHEN** the process on that tty holds another session id
- **THEN** autoclose keeps the tab and types nothing

### Requirement: HOME-533 Tabs opened outside the home get the hooks
Every Claude Code launch line of `term.sh` SHALL carry the close-signal hooks with `--settings` while `term.close_on_read` is on.

#### Scenario: A worker in a code repository
- **WHEN** `term.sh open <repo folder>` starts a worker
- **THEN** its launch line holds `--settings` with the PostToolUse, UserPromptSubmit and Stop hooks of close-signal

### Requirement: HOME-534 A tab blocked for an hour is escalated
`term.sh finished --json` SHALL give `minutes` since the Claude Code session last changed its status (null when unknown), and the orchestrate skill SHALL escalate a tab with `keep:dialog` or `keep:no-final` whose `minutes` reached `term.escalate_after` (default 60).

#### Scenario: A question open for two hours while the owner is away
- **WHEN** a worker waits at a question for 120 minutes and the owner is away
- **THEN** the orchestrator parks it with its question on the issue and re-asks it when the owner returns
