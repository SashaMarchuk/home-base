bump: minor
### Added
- `term.sh finished --probe`: a finished tab whose only doubt is text in its box gets the box probe, so a Claude Code suggestion reads `closable` (was `unsure:box`) and a real draft `keep:draft`; plain `finished` stays read only. The orchestrate skill runs `finished --probe` (HOME-525).
