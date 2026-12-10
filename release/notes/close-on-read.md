bump: minor
### Added
- The owner's read answer closes a finished session by itself: a new hook (`scripts/hooks/close-signal`, Claude Code and Codex) marks the session when the owner picks or types the read word after the run's final record, and at the end of that turn starts a one-shot `term.sh autoclose` that closes the tab through `close` (every check, the box probe). No daemon, nothing for the model to remember (HOME-530, HOME-532).
- `home-log finish` records the time of the final record in `.local/finished/<run>` (HOME-531).
- `term.sh open` gives Claude Code workers in any folder the close-signal hooks through `--settings` (HOME-533).
- `term.sh finished --json` gives `minutes` since the session's status changed; the orchestrator escalates a tab blocked for `term.escalate_after` minutes (HOME-534).
- Sessions the owner opens by hand in the home get the hook once `.claude/settings.json` holds the new `PostToolUse`, `UserPromptSubmit` and `Stop` entries of `templates/settings.json` (base-update names the change; without them those tabs keep the orchestrator's `finished --probe` path). Codex asks once per home to trust the two new hooks ("Hooks need review").
