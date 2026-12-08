## ADDED Requirements

### Requirement: HOME-507 A TODO is saved before anything is asked
The `todo` skill SHALL open the issue (label `todo`, a status label, and the first body line `Due: YYYY-MM-DD` when a date was given) before it asks the owner anything, SHALL NOT claim it, and SHALL report it as saved only after reading the issue back. When the home is unclear it SHALL save in this home and ask afterwards whether to move it.

#### Scenario: A capture with a date
- **WHEN** the owner asks to add "renew the domain" for 2026-12-20
- **THEN** an issue with the label `todo`, `status:inbox` and the first body line `Due: 2026-12-20` exists before the reply, and the reply holds its link

### Requirement: HOME-508 home-log new --due
`scripts/home-log new --due <date>` SHALL exit 2 and open nothing when the date is not a real `YYYY-MM-DD` date; otherwise it SHALL put `Due: <date>` as the first body line, and SHALL open the issue as `status:ready` when the date is today or earlier (unless `--status` or `--start` is given), else as `status:inbox`.

#### Scenario: An impossible date
- **WHEN** `--due 2026-02-30` is given
- **THEN** it exits 2 and no issue is opened

### Requirement: HOME-509 Due TODOs come back on their date
`scripts/home-due` SHALL read the open issues once and print `DUE <repo>#<n> <date> <title>` for each issue with a `Due:` line whose date is today or earlier and that is `status:inbox` or has no status label, `TODO-NO-STATUS` for a `todo` issue with no status label and `TODO-BAD-DATE` for a `Due:` value that is not a real date; it SHALL change nothing. With `--apply` it SHALL move each due issue to exactly `status:ready`, give a status-less `todo` issue `status:inbox` (or `status:ready` when due), write no comment, and a second run SHALL move nothing. A GitHub read error SHALL exit 6.

#### Scenario: Apply twice
- **WHEN** an inbox TODO is due today and `scripts/home-due --apply` runs twice
- **THEN** the first run moves it to `status:ready` and prints it, and the second run prints no `DUE` line

#### Scenario: A sentence that starts with "Due"
- **WHEN** an issue body has the line "Due to the outage, nothing."
- **THEN** home-due does not report that issue

### Requirement: HOME-510 Where the due check runs
Session start SHALL print the `scripts/home-due` report without `--apply`, with its own time limit, before the sweep. The orchestrate queue step and the daily `home-sweep` workflow SHALL run `scripts/home-due --apply`.

#### Scenario: A worker session starts
- **WHEN** a worker session opens while a TODO is due
- **THEN** its start report lists the TODO and no label changes

## MODIFIED Requirements

### Requirement: HOME-010 Fixed label set
`scripts/labels` SHALL create or update, safely when run twice, the labels `status:inbox`, `status:ready`, `status:claimed`, `status:parked`, `status:blocked`, `status:delegated`, `status:review`, the owner label named by `labels.needs_owner` (default `needs-owner`), `needs-summary`, `base-sync`, `dreams` and `todo`.

#### Scenario: Run twice
- **WHEN** `scripts/labels` runs on a repo where the labels already exist
- **THEN** it updates their colours and descriptions and reports `labels: ok`

#### Scenario: No repo
- **WHEN** neither `home.config` nor `--repo` names a repo
- **THEN** it exits 2
