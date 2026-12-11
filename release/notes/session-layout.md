bump: minor
### Added
- Session layout per place: `term.layout`, `term.role.<role>.layout` and `term.group.<g>.layout` in `.local/config`. A value is `tabs`, or `grid:<C>x<R>` for panes of one tab, filled row by row, with the next tab when a tab is full. Open, resume, reopen, thaw and regroup place sessions by it (HOME-540, HOME-541; home#219).
- `term.order=open|home-first|tree`: reopen and thaw launch in the order of the homes tree (`home-tree.md`), and tabs are sorted by it (HOME-542).
- regroup moves one pane out of a split tab, and into its place's grid (HOME-543). `iterm-move.py --pane`, `scripts/term/iterm-layout.py`.
### Changed
- The default layout is `grid:4x2`: up to 8 sessions of a place on one screen, then the next tab. `term.layout=tabs` keeps the old behaviour. A new window for a grid fills the screen. A session with no place is tagged `general` (HOME-544).
### Fixed
- A tab created a moment ago is tagged with its place again after a short wait, instead of being left untagged (iTerm2 lists it only after a delay).
