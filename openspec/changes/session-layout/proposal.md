# Session layout: pane grids, tabs and the order of homes

## Why
The owner wants to see his sessions at once: all orchestrators on one screen, and workers up to 8 per tab (4 across, 2 rows), with the next tab when one is full. Other people may want tabs only, or a mix. Sessions should also come back in the order of the tree of homes (home-tree.md) after a reboot (home#219).

## What changes
- New HOME-540: a layout per place, read from `.local/config` only: `term.layout` (default `grid:4x2`), `term.role.<role>.layout`, `term.group.<g>.layout`; values `tabs` or `grid:<C>x<R>` (1 to 8 each). Open, resume, reopen and thaw place each new session by it.
- New HOME-541: a grid tab holds only panes tagged with its place, as columns of rows. Cells fill row by row, and a cell left by a closed pane fills first. A full tab gives the next tab in the same window. A new window for a grid takes the main screen's usable area. Without the mover (`term.iterm_python`) a session opens as a tab, with a note.
- New HOME-542: `term.order=open|home-first|tree` (default `open`). reopen and thaw launch in that order, and after each launch and regroup the window's tabs are sorted by it.
- New HOME-543: regroup moves a single pane out of a tab split into panes; the other panes stay. A pane that comes into a window of its place joins a grid tab with a free cell there.
- New HOME-544: a session with no place (no groups, no role window) is tagged `general`, so its grid can be found; a grid tab is never a tab of another place.
- Changed: a grid pane gets no tab title (each pane shows its own session's name); with `term.names=off` no title is cleared either. Each pane is tagged with its layout (`user.home_layout`), so a grid never takes the tab of a session that wants a tab of its own. Tagging retries for some seconds, because iTerm2 lists a tab created a moment ago only after a delay.

## Impact
- New `scripts/term/iterm-layout.py`; `iterm-move.py --pane`; `scripts/term/term.sh`, `sessions.sh`, `recover.sh`, `thaw.sh`; the fake backend and a stand-in `iterm2` module for tests; `layout.test.sh`; `templates/home.config`; the orchestrate skill.
- The default changes what a home sees after the update: new sessions of a place open as panes of a 4x2 grid, not as tabs. `term.layout=tabs` in `.local/config` keeps the old behaviour.
- Not covered: a pane whose session ended but whose shell stays open keeps its cell until the owner closes it. Inside a grid, a single open takes the next free cell, so pane order follows launch order; only reopen and thaw (which launch in order) and tab sorting follow `term.order`.
