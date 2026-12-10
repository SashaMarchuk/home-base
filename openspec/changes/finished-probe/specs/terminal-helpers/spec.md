## ADDED Requirements

### Requirement: HOME-525 finished --probe proves the box of a finished tab
`term.sh finished --probe` SHALL run the box probe only on a tab whose every other check of close passed and whose box shows text, SHALL report `closable` when the probe returns `empty` or `suggestion` and `keep:draft` on a draft, SHALL leave any other result as `unsure:box`, and SHALL type nothing into any other tab; without `--probe`, `finished` SHALL send no key.

#### Scenario: A suggestion in a finished tab
- **WHEN** `finished --probe` runs on a finished tab whose box shows only a suggestion
- **THEN** the verdict is `closable`, and only one `x` and one backspace were typed

#### Scenario: A draft in a finished tab
- **WHEN** `finished --probe` runs on a finished tab whose box holds an unsent draft
- **THEN** the verdict is `keep:draft` and the draft is unchanged
