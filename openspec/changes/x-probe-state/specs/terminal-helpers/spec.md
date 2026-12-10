## MODIFIED Requirements

### Requirement: HOME-522 State exits 3 on text in the box, and the probe verb
`term.sh state` SHALL print `text`, never `draft`, when the box holds text, SHALL exit 3 then, and SHALL name `term.sh probe` on stderr; `term.sh probe <target>` SHALL run the box probe on a running tab this home opened or adopted and print `box=empty|suggestion|draft|unsure`, exiting 0 only for `empty` and `suggestion`, and SHALL print `box=unsure` on every refusal.

#### Scenario: Chained close
- **WHEN** `term.sh state X && term.sh close X` runs on a tab with text in its box
- **THEN** close does not run and the text stays

#### Scenario: A suggestion is not called a draft
- **WHEN** `term.sh state` runs on a tab whose box shows only a dim suggestion
- **THEN** it prints `text` and exits 3, and `term.sh probe` on that tab prints `box=suggestion`

#### Scenario: Probe refused
- **WHEN** `term.sh probe` runs on a dialog, a running turn or a live tab outside the registry
- **THEN** it prints `box=unsure`, exits non-zero and types nothing
