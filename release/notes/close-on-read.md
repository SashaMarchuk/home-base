bump: minor
### Added
- The owner's read answer closes a finished session by itself: a new hook (`scripts/hooks/close-signal`, Claude Code and Codex) marks the session when the owner picks or types the read word after the run's final record, and at the end of that turn starts a one-shot `term.sh autoclose` that closes the tab through `close` (every check, the box probe). No daemon, nothing for the model to remember. Codex runs its hooks in a background app-server with no tab, so for Codex the closer finds the one Codex tab in that folder whose screen shows both the thread's name and the turn's last reply, and never relabels a tab recorded for another thread. A prompt after the read answer cancels the closer (HOME-530, HOME-532).
- `home-log finish` records the time of the final record in `.local/finished/<run>` (HOME-531).
- `term.sh open` gives Claude Code workers in any folder the close-signal hooks through `--settings` (HOME-533).
- `term.sh finished --json` gives `minutes` since the session's status changed; the orchestrator escalates a tab blocked for `term.escalate_after` minutes (HOME-534).
- Sessions the owner opens by hand in the home get the hook once `.claude/settings.json` holds the new `PostToolUse`, `UserPromptSubmit` and `Stop` entries of `templates/settings.json` (base-update names the change; without them those tabs keep the orchestrator's `finished --probe` path). Codex asks once per home to trust the two new hooks ("Hooks need review").
### Fixed
- `adopt` (and park or close with `--adopt`) records a session started with `--resume <id> --fork-session` under its new id from the session file, not the id it was forked from.
- A screen read that iTerm2's AppleScript fails once while it redraws is read once more before the tab counts as gone, so a probe no longer leaves its `x` behind on that error.
