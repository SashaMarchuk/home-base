## ADDED Requirements

### Requirement: HOME-540 A layout per place
Each session that `term.sh` opens, resumes, reopens or thaws in an iTerm2 window SHALL be placed by the layout of its place. The layout is `term.role.<role>.layout`, else `term.group.<g>.layout`, else `term.layout`, else `grid:4x2`, all read from `.local/config` only. A value SHALL be `tabs` (one session per tab) or `grid:<C>x<R>` with C and R from 1 to 8. Any other value SHALL mean `tabs`, with a note. A tmux pane and an `open --tmux` session SHALL never be placed by a layout.

#### Scenario: The default
- **WHEN** nine sessions of one group open with no layout key
- **THEN** sessions 1 to 8 are panes of one tab, 4 across and 2 rows, and session 9 opens the next tab in the same window

#### Scenario: Mixed
- **WHEN** `term.layout=tabs` and `term.role.orchestrator.layout=grid:4x2`
- **THEN** orchestrators share one grid tab and each worker has a tab of its own

### Requirement: HOME-541 Grid tabs
A pane SHALL be added only to a tab in the place's window where at least one pane carries the tag `user.home_place` of that place, every other pane is an untagged pane that runs only a login shell (such as the owner's own idle shell), no pane carries a `user.home_layout` tag of another layout (each launch tags its pane with its layout, `tabs` or `grid:<C>x<R>`), and the panes form columns of rows. Cells SHALL fill row by row: the first row up to C columns, then the next rows column by column. A cell that a closed pane left SHALL fill first; a column whose panes all closed while the other columns keep more than one row SHALL NOT be made again (iTerm2 would nest the split), so that tab takes fewer sessions. A tab with C×R panes SHALL be full, and the session SHALL open as a new tab in the same window. The pane SHALL start with its launch command, typing nothing, and the focus SHALL go back to where it was. A new window opened for a grid SHALL take the usable area of the main screen. Without the mover (`term.iterm_python`) the session SHALL open as a tab, with a note.

#### Scenario: Another place's tab
- **WHEN** a worker opens and the only tab with room in that window holds an orchestrator pane, or an untagged pane that runs a program
- **THEN** the worker opens a new tab; no pane is added there

#### Scenario: A role's grid in a group's window
- **WHEN** `term.layout=tabs`, `term.role.orchestrator.layout=grid:4x2`, no role window, and a worker then an orchestrator open in one group's window
- **THEN** the orchestrator opens a tab of its own; the worker's tab stays a single pane

#### Scenario: Reopen after a loss
- **WHEN** a pane of a grid is lost and `term.sh reopen --lost` runs
- **THEN** the session comes back as a pane of its place's grid

### Requirement: HOME-542 The order of homes
`term.order` (`.local/config`) SHALL be `open` (default), `home-first` or `tree`. A session's home SHALL be the `home.config` repo in its folder, else its group's home, else this home. With `tree`, its key SHALL be the position of that home in the first block of `home-tree.md`; with `home-first`, 0 for this home and 1 for the others. `reopen` and `thaw` SHALL launch their sessions sorted by key, then by group order. After each launch and after regroup, the tabs of the window SHALL be sorted by key, a tab by the smallest key of its panes (stable; this needs the mover).

#### Scenario: Reopen by the tree
- **WHEN** the orchestrators of a home and of the homes below it are reopened with `term.order=tree`
- **THEN** they come back in the order of home-tree.md, and fill the orchestrators' grid in that order

### Requirement: HOME-543 Regroup and panes
`regroup` SHALL move a pane out of a tab split into panes alone, and leave the other panes where they are. A pane or a tab that moves into a window of its place SHALL join a grid tab there with a free cell (the place's layout), else it SHALL become a tab there. When the session that left a cell is gone but its pane stays open as a shell, the pane keeps its cell. Every other regroup rule SHALL stay: a busy tab, a tab with background work, text in its box, or a screen it cannot read SHALL never move.

#### Scenario: A worker inside the orchestrators' grid
- **WHEN** regroup runs and a worker's pane sits in the orchestrators' grid tab
- **THEN** only that pane moves to the worker's group window; the orchestrators' grid stays as it is

### Requirement: HOME-544 A session without a place
A session opened with no group and no role window SHALL open in the current window and be tagged `general`. Its grid SHALL be a tab of `general` panes there, never the calling session's tab of another place.

#### Scenario: No groups
- **WHEN** a home without `term.groups` opens two workers from an orchestrator's tab
- **THEN** both are panes of one new tab beside the orchestrator's tab
