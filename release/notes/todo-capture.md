bump: minor
### Added
- TODO capture: the `todo` skill saves a "for later" item at once (label `todo`, optional `Due:` date) and asks only after the save (HOME-507).
- `scripts/home-log new --due YYYY-MM-DD` writes the Due line; a date already come opens the issue as ready (HOME-508).
- `scripts/home-due [--apply]` brings TODOs back on their date and reports captures with no status or a bad date; session start shows the list, the orchestrator's queue step and the daily `home-sweep` workflow move them to ready (HOME-509, HOME-510).
- `scripts/labels` makes the label `todo`; run it once after the update.
### Changed
- The `task` skill no longer triggers on "remember to do X": a quick capture is the `todo` skill.
