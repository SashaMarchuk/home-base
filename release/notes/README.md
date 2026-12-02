# Release notes waiting for the next release

Each change to the base (a branch, a pull request) adds one file here, `<branch name>.md`, and never edits `VERSION` or `CHANGELOG.md`. Two changes made at the same time then never conflict there.

```
bump: minor
### Added
- What a home gets, one line per change, in plain words (HOME-nnn).
### Fixed
- ...
```

- `bump:` is `patch` (a fix), `minor` (something new, nothing to do by hand) or `major` (a home must do something by hand: add a `### Do by hand` section that says what).
- Sections, in this order: Added, Changed, Deprecated, Removed, Fixed, Security, Do by hand.

At release time `release/assemble` reads every note, writes the next version into `VERSION` (the largest bump wins), adds one section to `CHANGELOG.md` and deletes the notes. See "Making a release" in the README.
