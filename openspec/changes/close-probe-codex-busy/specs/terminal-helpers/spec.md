## ADDED Requirements

### Requirement: HOME-524 A Codex turn is read from its rollout log
On a Codex tab the box probe SHALL type nothing unless the thread's rollout log can be read and its last turn event (`task_started`, `task_complete` or `turn_aborted`) is not `task_started`, and `park` with a dialog open SHALL probe the box once the dialog is cancelled, refusing on a draft there.

#### Scenario: Codex turn running
- **WHEN** `park --adopt` runs on a mapped Codex tab whose rollout log ends with `task_started`
- **THEN** it exits 3, types nothing and the session runs on

#### Scenario: Rollout log unreadable
- **WHEN** the Codex thread's rollout log cannot be found or read
- **THEN** the probe refuses and nothing is typed

#### Scenario: Draft under a dialog at park
- **WHEN** `park` runs on a tab with a dialog open over a draft
- **THEN** the dialog is cancelled, the draft stays, no `/exit` is typed and park exits 3
