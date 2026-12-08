bump: minor
### Added
- Tabs carry their place: `term.sh open`, `resume`, `thaw` and `reopen` tag each new iTerm2 tab with its place (a session variable, nothing is typed), and every home reads it. An orchestrator another home opened now counts as an orchestrator, not by its folder (HOME-507).
- `term.sh regroup` moves tabs into their group's window when `term.iterm_python` in `.local/config` names a Python with the `iterm2` module (iTerm2's Python API on). It reads each tab first and never moves a busy tab, one with background work or a draft. `--all` also sorts tabs this home did not open. Without the key it prints the plan as before (HOME-508).
- Layout keys: `term.role.orchestrator.first=on` puts an orchestrator first in its group's window; `term.classify=<command>` picks the group of a folder no group names (any wrong answer keeps `general`) (HOME-509).
