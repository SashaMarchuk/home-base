## 1. Place tag
- [x] 1.1 `be_tags` / `be_tag` (AppleScript session variable `user.home_place`), fake backend
- [x] 1.2 `launch_tab` tags each new tab; survey reads `tag` and uses it for tabs this home did not open
## 2. Moving
- [x] 2.1 `scripts/term/iterm-move.py` (iTerm2 Python API), `be_move` bounded by a timeout, fake backend
- [x] 2.2 `regroup` moves with a screen check per tab; `--all`; one new window per group; tags own tabs
## 3. Open
- [x] 3.1 `term.role.<role>.first=on`
- [x] 3.2 `term.classify` with checks and a timeout
## 4. Docs and tests
- [x] 4.1 Tests on the fake backend (must-pass and must-fail)
- [x] 4.2 Template keys, orchestrate skill, release note
