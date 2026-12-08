## ADDED Requirements

### Requirement: HOME-520 The box probe
Before `send` types and before `close`, `park` and `freeze` end a session, `term.sh` SHALL type one `x` into the input box and read the box back, an empty box included: only `x` back means empty or a suggestion, and after one backspace the box SHALL be empty or show that same suggestion again; the earlier text plus one `x` means an unsent draft, and after one backspace the draft SHALL read back unchanged and the call SHALL refuse with exit 3, printing `draft: <text>`; when the marker is not seen or the box changes in any other way, no backspace SHALL be typed and the call SHALL refuse with exit 3 as `unsure`. A dialog, a running turn, vim normal mode or a screen without a box SHALL never be probed.

#### Scenario: Empty box
- **WHEN** `close` runs on a finished session with an empty box
- **THEN** it types `x`, one backspace, then `/exit`, and prints `box=empty`

#### Scenario: Unsent draft
- **WHEN** the box holds text the owner typed
- **THEN** exactly one `x` and one backspace are typed, the text stays, `close` exits 3 and prints `draft: <text>` and `box=draft`

#### Scenario: Marker lost
- **WHEN** the typed `x` never shows in the box
- **THEN** no backspace is typed and the call exits 3 with `box=unsure`

#### Scenario: Vim normal mode
- **WHEN** the screen shows `-- NORMAL --` under the box
- **THEN** nothing is typed and the call exits 3

### Requirement: HOME-521 What the box held is recorded
Every probe SHALL add one line to `.local/box-log.jsonl` with the verb, tty, session id, the result and the text shown, and save a draft's text in `.local/drafts/`; that text SHALL never be written to git or to an issue. `close` and `park` SHALL print `box=<result>` as the last field of their `CLOSED` and `PARKED` lines and record it in the registry, and `park` SHALL write `Input box: <result>` in its checkpoint. `term.close_with_draft` SHALL act only with `refuse`.

#### Scenario: Close over a suggestion
- **WHEN** `close` clears a suggestion and closes the tab
- **THEN** its line ends with `box=suggestion` and the suggestion text is in `.local/box-log.jsonl`

### Requirement: HOME-522 State exits 3 on text in the box, and the probe verb
`term.sh state` SHALL exit 3 when it prints `draft`, and `term.sh probe <target>` SHALL run the box probe on a running tab this home opened or adopted and print `box=empty|suggestion|draft|unsure`, exiting 0 only for `empty` and `suggestion`.

#### Scenario: Chained close
- **WHEN** `term.sh state X && term.sh close X` runs on a tab with text in its box
- **THEN** close does not run and the text stays

### Requirement: HOME-523 Codex and tall boxes are read
The box reader SHALL read Codex's input box (its last `›` line near the bottom and the indented lines under it, up to a blank line), SHALL treat a `› 1.` line as a dialog option and Codex's lower-case key hints (`enter confirm · esc skip`) as a dialog, and SHALL read a Claude Code draft taller than its box, whose top rule shows `↑ N more`, as text in the box.

#### Scenario: Codex dialog
- **WHEN** a Codex tab shows a trust or approval dialog
- **THEN** it is a dialog and nothing is typed
