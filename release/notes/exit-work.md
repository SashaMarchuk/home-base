bump: minor
### Added
- `term.sh close --stop-tasks`: ends a finished session together with its crons, shells and monitors. Without it, close answers Claude Code's exit dialog with "Stay" and names what still runs (HOME-545).
- `term.close.pass_work`: background work that may stop with a finished session. The default is a passive artifact monitor, so a tab that published an artifact closes after the read answer (HOME-545, HOME-546).
### Fixed
- close no longer leaves Claude Code's "Background work is running" dialog open and waits on a process that cannot end; freeze keeps such a tab (`kept:background`), since a resume does not bring stopped crons back (HOME-545).
- A Codex tab gets its thread id even though Codex runs the session-start hook with no tab: from the one thread of its folder whose title the tab shows (HOME-547).
