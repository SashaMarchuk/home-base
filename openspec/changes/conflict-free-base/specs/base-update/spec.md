## ADDED Requirements

### Requirement: HOME-499 The home's edits are merged into the release
For each base-owned file (and the base block of `CLAUDE.md`) whose content differs from both the release the home is on and the target release, `scripts/base-update` SHALL merge the home's edit into the target release's content (three-way, the old release as the base). A clean merge SHALL be committed with the release and listed. On a conflict the commit SHALL hold the release's file, the working tree SHALL hold the merge with markers naming the release, the old release and this home, the files SHALL be listed and the command SHALL exit 4. An edit to code (anything under `scripts/`, `.githooks/` or `.github/`, `.codex/hooks.json`, the hook and plugin templates `templates/settings.json` and `templates/codex-config.toml`, any executable file) SHALL never be kept on its own: the commit and the working tree SHALL keep the release's file, and the merge (clean or with markers) SHALL wait, not executable, in `.local/base-update/review-<to>/`, listed under `HELD`, exit 4, and the update commit SHALL run no commit hook. A file the merge cannot take (removed by the release, new in it, binary or a link) SHALL take the release and be listed. A copy of every edit SHALL be saved as before. `--dry-run` SHALL name what would be kept and what would conflict and change nothing; a rollback SHALL merge the same way.

#### Scenario: An edit the release does not touch
- **WHEN** a home edited `templates/settings.json` and the release did not change it
- **THEN** the update keeps the edit in its commit and exits 0

#### Scenario: A clean edit to a script
- **WHEN** a home edited `scripts/new-thing` and the edit merges cleanly
- **THEN** the commit and the working tree hold the release's file, the merge waits in `.local/base-update/review-vB/scripts/new-thing`, it is listed under `HELD` and the exit is 4

#### Scenario: A conflict
- **WHEN** the home and the release changed the same lines of the base block of `CLAUDE.md`
- **THEN** `HEAD:CLAUDE.md` has the release's block, the working tree holds `<<<<<<< release vB`, `||||||| base vA` and `>>>>>>> this home`, and the exit is 4

#### Scenario: A marker left behind
- **WHEN** a commit holds a line `>>>>>>> this home`
- **THEN** `scripts/checks/run` fails and names the file

### Requirement: HOME-500 Release notes per change
Each change to the base SHALL add one note `release/notes/<name>.md` (a `bump:` line, then Keep a Changelog sections) and SHALL NOT edit `VERSION` or `CHANGELOG.md`. `release/assemble` SHALL take the largest bump among the notes, write the next version into `VERSION`, add one merged `CHANGELOG.md` section, delete the notes, and refuse (changing nothing) with no notes, a malformed note, or a major bump without `### Do by hand`. `release/` SHALL be base-only.

#### Scenario: Two parallel changes
- **WHEN** one open change adds a patch note and another a minor note
- **THEN** neither conflicts with the other, and the release made from both is the next minor with both lines

## MODIFIED Requirements

### Requirement: HOME-127 The home's edits are saved before they are replaced
Before it changes a base-owned file whose content differs from both the release the home is on and the target release, `scripts/base-update` SHALL save the home's edits as a patch against the release the home is on in `.local/base-update/<from>-to-<to>-<UTC time>.patch` and then merge them as in HOME-499. The `base-update` skill SHALL resolve each conflict keeping both changes where they fit, ask the owner when the two changes contradict or the file is a guard or a hard rule (`scripts/hooks/`, `scripts/lib/sensitive-patterns`, `.githooks/`, the Hard rules of the base block), and open one `base-sync` issue only for an edit the release could not take.

#### Scenario: An edited base script
- **WHEN** the home edited `scripts/tool` and updates
- **THEN** the patch holds the edit and applies to the old release's file

#### Scenario: Unchanged base files
- **WHEN** a base file differs from the old release only because the release changed it
- **THEN** it is not in the patch

### Requirement: HOME-054 Base-owned paths are fixed in the base
A home SHALL never edit a base-owned path on purpose; a fix to one is made in the base. An edit made anyway is kept by updates as in HOME-499.

#### Scenario: Bug in a base script
- **WHEN** a home finds a bug in `scripts/home-log`
- **THEN** the fix is made in the base and reaches the home through a base update

### Requirement: HOME-476 Releases
The base SHALL publish releases as annotated SemVer tags `vX.Y.Z`, each with a section `## [X.Y.Z] - <date>` in `CHANGELOG.md` made by `release/assemble` (Keep a Changelog; a major release lists what to do by hand) and a GitHub release whose notes are that section. `main` SHALL move only at a release: the branch that merges runs `release/assemble` as its last commit.

#### Scenario: A release
- **WHEN** the maintainer publishes `main`
- **THEN** its commit carries the tag `v$(cat VERSION)` and `CHANGELOG.md` has that version's section
