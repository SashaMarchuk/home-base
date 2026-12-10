bump: minor
### Changed
- `term.sh state` prints `text` instead of `draft` for text in a session's input box: only `term.sh probe` (one `x` typed and read back) may call it a draft. Rule 10 and the orchestrate skill: no question to the owner and no erase over box text before the probe; `box=unsure` stays unproven text (HOME-522).
### Fixed
- `term.sh probe` prints `box=unsure` on every refusal, and `freeze` reports an unproven box as `kept:unsure`, not `kept:draft` (HOME-522).
