bump: minor
### Added
- `term.sh probe <target>`: types one `x` into a tab's input box, reads it back and says what the box held: `box=empty`, `suggestion`, `draft` or `unsure` (home#188).
- Every probe is written to `.local/box-log.jsonl`, and a draft's text to `.local/drafts/`, so you always know what a closed tab's box held. `close` and `park` print `box=...`, and `park` writes it to the issue (home#188).
### Changed
- `send`, `close`, `park` and `freeze` probe the box every time, an empty box too. A draft, or a box that does not read back as expected, refuses with exit 3 and prints `draft: <text>`; the backspace is typed only when the `x` was seen (home#188).
- `term.sh state` exits 3 when it prints `draft`, so `state && close` never runs past text in the box (home#188).
### Fixed
- Codex tabs: the input box (`›`) and Codex dialogs (`enter confirm · esc skip`) are read; before, every Codex box read as missing. A Claude Code draft taller than its box (`↑ N more`) reads as text, not as no box (home#188).
