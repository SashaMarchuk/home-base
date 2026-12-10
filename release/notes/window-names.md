bump: minor
### Added
- Every session open names its window and tab: open, resume, reopen and thaw set the window's title to its group's name (`term.group.<g>.title` in `.local/config`, or the role's window name) and fix a wrong one; the tab shows the session's name, set by a one-shot check only when the agent does not show it (a resumed tab that shows "Chat"). Through the iTerm2 Python API (`term.iterm_python`), typing nothing, no daemon (HOME-535, HOME-536).
- A group with no title is named once by the cheapest model of `launch.command` (`scripts/term/name-window`; `term.name_window` names another command, `off` none) and the name is kept in `.local/window-titles.json` (HOME-537).
- `term.sh names [--dry-run]` checks and fixes the names of this home's live tabs and their windows; `regroup` runs it after its moves (HOME-538).
- `adopt` keeps a tab's own title as its name, so `reopen` brings it back under that name (HOME-539).
### Changed
- `survey --json` gives a title set on the tab as the tab's title.
