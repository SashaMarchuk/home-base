## Why
An owner with several homes (a parent and its children) runs many tabs at once. Each home placed its tabs by its own registry and folder rules only. A tab another home opened counted by its folder, so an orchestrator of a child home looked like a tab of its folder's group: the parent's `regroup` then planned to move its own orchestrator out of the shared orchestrators' window. Tabs that landed in a wrong window stayed there, because the iTerm2 AppleScript backend cannot move a tab, and `regroup` only printed a plan. The owner asked for a reliable, configurable layout that works for every kind of user and changes nothing for a home without terminal helpers.

Facts used (checked on a real machine, iTerm2 3.7.9):
- A session variable `user.<name>` can be set and read through AppleScript (`set variable named "user.home_place"`, `variable named ...`). Every process that talks to iTerm2 reads the same value, so every home sees it.
- The iTerm2 Python API (`Window.async_set_tabs`, `Tab.async_move_to_window`) moves a tab into another window or a new one. The session keeps running, its tty does not change, and a window left without tabs closes.
- A read of all tabs right after a move can briefly miss a tab; a short wait fixes it.

## What Changes
- New HOME-507: the place tag. `open`, `resume`, `thaw` and `reopen` tag each new tab with its place (`user.home_place`: its role's window, else its group). `regroup` tags this home's live tabs. `survey --json` reads the tag (`tag`) and uses it as the `place` of a tab this home did not open (or whose entry is stale). A tab without a tag still counts by its folder.
- New HOME-508: `regroup` moves tabs. With `term.iterm_python` (a Python with the `iterm2` module) it moves each planned tab with `scripts/term/iterm-move.py`, one at a time. It reads each tab's screen first and never moves a busy tab, a tab with background work or a draft (`SKIP <tty>: <state>`, exit 1). Without the key it moves nothing (exit 3), as before. `--all` also plans tabs this home did not open, by tag or folder. Tabs of one group that leave a shared window go into the same new window.
- New HOME-509: layouts and classification on open. `term.role.<role>.first=on` puts the tab first in its window (by the mover; without it, the tab stays last and open still succeeds). `term.classify=<command>` classifies a folder no group's folders cover: the command gets the folder and the groups and prints one group. Any other answer, a failure or a timeout keeps `general`.

## Impact
- `scripts/term/term.sh` (`be_tags`, `be_tag`, `be_move`, `launch_tab`, `open`, `classify_dir`), `scripts/term/sessions.sh` (survey `tag` and `place`), `scripts/term/recover.sh` (`regroup`), new `scripts/term/iterm-move.py`; the fake backend; tests (must-pass and must-fail).
- `templates/home.config` lists the new machine keys; the orchestrate skill says `regroup` moves tabs.
- No new dependency for a home that sets none of the keys: placement is as before, and `regroup` without a mover still prints its plan and exits 3.
- Limit: a tab opened outside `term.sh` (by hand, or by another tool) lands where that tool puts it. It counts by its folder until something tags it, and it moves on the next `regroup --all`.
