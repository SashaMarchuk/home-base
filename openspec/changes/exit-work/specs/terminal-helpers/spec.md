## ADDED Requirements

### Requirement: HOME-545 close answers only its own background-work dialog
After typing `/exit`, `term.sh close` SHALL answer Claude Code's "Background work is running" dialog only by the number of the row labelled "Exit and stop tasks" when `--stop-tasks` was given or every listed item matches `term.close.pass_work` (default `^monitor · live updates for artifact`), and otherwise by the row labelled "Stay" (Esc when it has none), then exit 3 naming the items; it SHALL never pick "Move to background and exit", and SHALL exit 5 when the dialog stays open. A footer that counts "background tasks" SHALL let the dialog decide; a footer that counts "shells" SHALL still refuse before anything is typed. `term.sh freeze` SHALL answer it as close does without `--stop-tasks` and list a kept tab as `kept:background`.

#### Scenario: A session holds a cron
- **WHEN** close runs on a finished session that holds a scheduled task, without `--stop-tasks`
- **THEN** "Stay" is picked, close exits 3 naming the task, and the session runs on

#### Scenario: Only a passive artifact monitor
- **WHEN** the dialog lists only "monitor · live updates for artifact ..."
- **THEN** close picks "Exit and stop tasks" and the session ends

#### Scenario: An item that reads like an option row
- **WHEN** an item's text holds "2. Stay"
- **THEN** it is read as an item, not a row, and the tab is kept

### Requirement: HOME-546 A passive monitor does not keep a read tab
The close-signal Stop hook SHALL count each background task as "<type> · <description>" and each cron as "scheduled task · <cron> · <prompt>", and SHALL start the closer only when every item matches `term.close.pass_work`; `term.sh autoclose` SHALL never pass `--stop-tasks`.

#### Scenario: A shell beside the monitor
- **WHEN** the turn ends with an artifact monitor and a shell
- **THEN** the tab is kept and the log names the shell

### Requirement: HOME-547 A Codex tab without a record
When `.local/codex-threads/<tty>` is missing, the Codex thread of a tab SHALL be taken only from exactly one unarchived CLI thread whose folder is the process's folder and whose title (at least 4 characters, first 40 compared) the tab shows, when no other Codex tab in that folder shows that title; the record is then written as session-start writes it. Otherwise the tab SHALL stay without an id (listed only).

#### Scenario: Two threads' titles on one tab
- **WHEN** a tab with no record shows the titles of two threads of its folder
- **THEN** it gets no id and nothing is typed into it
