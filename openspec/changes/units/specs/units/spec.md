## ADDED Requirements

### Requirement: HOME-503 Units are off without units.dir
Without a `units.dir` line in `home.config` or `.local/config`, `scripts/unit` SHALL exit 2 naming the missing key, `scripts/home-log new --unit` SHALL exit 2 and open no issue, and every other command SHALL behave as it does without the units feature; `scripts/home-status --by-unit` on a home with no `unit:` label on an open issue SHALL print exactly what `scripts/home-status` prints.

#### Scenario: A home without the key
- **WHEN** `home.config` has no `units.dir` line and the owner runs `scripts/unit list`
- **THEN** it exits 2 and says to add `units.dir=units`

#### Scenario: Status by unit with no unit label
- **WHEN** no open issue carries a `unit:` label
- **THEN** `scripts/home-status --by-unit` prints the same lines as `scripts/home-status`

### Requirement: HOME-504 A unit is a folder with one sentence
With `units.dir` set to a relative folder inside the home, `scripts/unit new <slug>` SHALL make `<units.dir>/<slug>/` holding `UNIT.md`, copying every file of `--from <folder>` when given; it SHALL refuse with exit 2 a slug that is not lower-case letters, digits and `-` (at most 45 characters), a `units.dir` that leaves the home, and a `--from` that holds a link or the new folder, and with exit 3 a unit that exists. `scripts/unit list` SHALL print one line per unit, `<slug>` and the first non-empty line of its `UNIT.md`, and SHALL read nothing else in the folder.

#### Scenario: A unit from the home's own template
- **WHEN** the owner runs `scripts/unit new cafe --from tools/unit-template`
- **THEN** `units/cafe/` holds a copy of that folder and `scripts/unit list` prints `cafe` with the first line of its `UNIT.md`

#### Scenario: A template with a link
- **WHEN** the `--from` folder holds a symbolic link
- **THEN** it exits 2 and makes no folder

### Requirement: HOME-505 A task carries its unit as a label
`scripts/home-log new --unit <slug>` SHALL add the label `unit:<slug>` to the new issue, or to the open issue with the same title, and SHALL create that label in the repo when it is missing without changing an existing label; it SHALL exit 2 and open no issue when units are off, when `scripts/unit list` has no such unit, or when `--repo` names another repo than this home's.

#### Scenario: The first task of a unit
- **WHEN** the repo has no label `unit:cafe` and a task is opened with `--unit cafe`
- **THEN** the label is created and the issue carries it

#### Scenario: A unit of another home
- **WHEN** `--unit cafe` is passed with `--repo` of another home
- **THEN** it exits 2 and opens nothing

### Requirement: HOME-506 Status and routing by unit
`scripts/home-status --by-unit` SHALL list each home's open issues under one `-- unit <slug>` line per unit label, by slug, then `-- no unit`, an issue with two unit labels under both. The `route` skill SHALL, for a request that stays in this home while `units.dir` is set, pick the unit from the `scripts/unit list` sentences only: one fit is that unit (`--unit <slug>` on the issue), none is no unit, and two or more SHALL be one question to the owner.

#### Scenario: Two units fit
- **WHEN** a request fits the sentences of two units
- **THEN** the owner gets one question naming both units, and no issue is opened until the answer
