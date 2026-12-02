## ADDED Requirements

### Requirement: HOME-501 Habits are recommendations
`recommendations.md` (a `flows` file) SHALL list every habit of work the base offers, one line per id. Each rule or step that is such a habit SHALL be marked `[rec: <id>]` where it is written, and SHALL apply only while on: `rec.<id>=on|off` (`.local/config` over `home.config`), else `rec.default`, else on. The safety and record rules SHALL stay unmarked hard rules, with their numbers unchanged. The session-start report SHALL name the recommendations that are off. Every marked id SHALL be listed and every listed id marked (a test checks both).

#### Scenario: A home made before recommendations
- **WHEN** a home has no `rec.*` key
- **THEN** every recommendation is on and nothing changes for it

#### Scenario: One turned off
- **WHEN** `rec.tab-names=off`
- **THEN** session-start prints it as off and the rules marked `[rec: tab-names]` are skipped

### Requirement: HOME-502 A new home picks its recommendations
The `configure` skill SHALL show each recommendation in plain words, recommend none and write `rec.on=<id>` per pick; `scripts/configure` SHALL write `rec.default=off` and `rec.<id>=on` for each pick (`rec.on=all` for all), and refuse an unknown id.

#### Scenario: Two picked
- **WHEN** the answers hold `rec.on=short-final` and `rec.on=caffeinate`
- **THEN** `home.config` holds `rec.default=off`, `rec.short-final=on` and `rec.caffeinate=on`, and every other recommendation is off
