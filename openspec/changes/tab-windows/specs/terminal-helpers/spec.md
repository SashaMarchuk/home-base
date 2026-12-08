## ADDED Requirements

### Requirement: HOME-507 The place tag
`term.sh open`, `resume`, `thaw` and `reopen` SHALL set the session variable `user.home_place` of each new iTerm2 tab to its place (the role's window name, else its group; no tag when it has neither), typing nothing; a real `regroup` SHALL set it on this home's live registered tabs; `survey --json` SHALL report it as `tag` and SHALL use it as the `place` of a claude or codex tab this home did not open or whose entry is stale, while this home's own entry always decides its own tabs.

#### Scenario: Another home's orchestrator
- **WHEN** home B opened an orchestrator tab (tagged `Orchestrators`) in a folder of group `g2`, and home A's orchestrator shares that window
- **THEN** home A's `regroup --dry-run` plans no move: the window holds only tabs of the place `Orchestrators`

#### Scenario: A tag on a tab this home opened
- **WHEN** a tab of this home's registry carries a tag that differs from its entry
- **THEN** the entry decides its place

### Requirement: HOME-508 Regroup moves tabs
`term.sh regroup` SHALL move each planned tab into its group's window (or the planned new window, the next tabs of the same group joining it) by `scripts/term/iterm-move.py` run with the interpreter `term.iterm_python` names (`.local/config`), bounded in time; it SHALL read each tab's screen first and move only a tab whose screen reads as idle or as an open dialog, printing `SKIP <tty>: <state>` for the rest (a screen the reader does not recognise included) and exiting 1 when any was skipped; without a mover it SHALL move nothing and exit 3; `--all` SHALL also plan live claude and codex tabs this home did not open, by their tag, else their folder's group; `--dry-run` SHALL move and tag nothing.

#### Scenario: A busy tab and a draft
- **WHEN** a tab to move runs a turn and another holds a draft
- **THEN** neither moves, no key reaches them, and the exit is 1

#### Scenario: No mover
- **WHEN** `term.iterm_python` is unset
- **THEN** `regroup` prints its plan, says nothing was moved and exits 3

### Requirement: HOME-509 Layout and classification on open
With `term.role.<role>.first=on`, `term.sh open` SHALL make a tab of that role the first tab of its window by the mover, and without a mover SHALL open it as before and say it stays last. With `term.classify=<command>`, `open` SHALL run `<command> <folder> <groups, comma-separated>` for a folder no group's folders cover, bounded in time, and SHALL take its one-line answer only when it names a configured group other than `general` (recorded with `group_from: classify`); any other answer, a failure, a timeout or a command that is not executable SHALL keep the `general` fallback.

#### Scenario: Orchestrator first
- **WHEN** `term.role.orchestrator.first=on` is set and an orchestrator opens from a folder of group `g1`
- **THEN** it opens in `g1`'s window and becomes its first tab

#### Scenario: A folder no group names
- **WHEN** the classifier prints `g2` for a new folder
- **THEN** the tab opens in `g2`'s window; when it prints an unknown name or hangs, the tab is `general`
