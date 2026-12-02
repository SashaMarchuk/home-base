#!/usr/bin/env bash
# Tests for release/assemble on a scratch copy (no network). Exit 0 when all pass.
set -u
SRC=$(cd "$(dirname "$0")/.." && pwd -P)
T=$(mktemp -d "${TMPDIR:-/tmp}/assemble-test.XXXXXX") || exit 1
trap 'rm -rf "$T"' EXIT
PASS=0; FAIL=0
ok() { PASS=$((PASS + 1)); }
bad() { FAIL=$((FAIL + 1)); echo "FAIL: $*" >&2; sed -n '1,10p' "$T/out" | sed 's/^/    /' >&2; }
mk() { rm -rf "$T/b"; mkdir -p "$T/b/release/notes"; cp "$SRC/release/assemble" "$T/b/release/"
  printf '1.5.0\n' > "$T/b/VERSION"; printf '# Changelog\n\nIntro.\n\n## [1.5.0] - 2026-12-01\n\n### Fixed\n- old fix\n' > "$T/b/CHANGELOG.md"
  printf 'readme\n' > "$T/b/release/notes/README.md"; }
run() { "$@" > "$T/out" 2>&1; RC=$?; }

# Two parallel notes: the larger bump wins, sections merge in order, notes go, README stays.
mk
printf 'bump: patch\n### Fixed\n- fix from a\n' > "$T/b/release/notes/a.md"
printf 'bump: minor\n### Added\n- feature from b\n### Fixed\n- fix from b\n' > "$T/b/release/notes/b.md"
run "$T/b/release/assemble" --date 2026-12-02
[ "$RC" = 0 ] && [ "$(cat "$T/b/VERSION")" = 1.6.0 ] && ok || bad "minor bump wins"
awk '/^## \[1.6.0\] - 2026-12-02/{f=1} f' "$T/b/CHANGELOG.md" | tr '\n' '|' | grep -q '^## \[1.6.0\] - 2026-12-02||### Added|- feature from b||### Fixed|- fix from a|- fix from b||## \[1.5.0\]' && ok || bad "one merged section above the last release"
[ ! -e "$T/b/release/notes/a.md" ] && [ ! -e "$T/b/release/notes/b.md" ] && [ -f "$T/b/release/notes/README.md" ] && ok || bad "notes removed, README kept"
grep -q '^Intro.$' "$T/b/CHANGELOG.md" && ok || bad "the changelog intro is kept"

# Dry run changes nothing; no notes refuses; a bad note refuses with nothing changed.
mk; printf 'bump: patch\n### Fixed\n- x\n' > "$T/b/release/notes/a.md"; cp "$T/b/CHANGELOG.md" "$T/c0"
run "$T/b/release/assemble" --dry-run
[ "$RC" = 0 ] && grep -q '1.5.1' "$T/out" && [ "$(cat "$T/b/VERSION")" = 1.5.0 ] && cmp -s "$T/c0" "$T/b/CHANGELOG.md" && [ -f "$T/b/release/notes/a.md" ] && ok || bad "dry run changes nothing"
mk; run "$T/b/release/assemble"
[ "$RC" = 1 ] && grep -q 'no notes' "$T/out" && ok || bad "no notes refused"
mk; printf 'bump: huge\n### Fixed\n- x\n' > "$T/b/release/notes/a.md"; run "$T/b/release/assemble"
[ "$RC" = 1 ] && [ "$(cat "$T/b/VERSION")" = 1.5.0 ] && ok || bad "bad bump refused"
mk; printf 'bump: patch\n### Misc\n- x\n' > "$T/b/release/notes/a.md"; run "$T/b/release/assemble"
[ "$RC" = 1 ] && grep -q 'unknown section' "$T/out" && ok || bad "unknown section refused"
mk; printf 'bump: major\n### Changed\n- x\n' > "$T/b/release/notes/a.md"; run "$T/b/release/assemble"
[ "$RC" = 1 ] && grep -q 'Do by hand' "$T/out" && ok || bad "major without Do by hand refused"
mk; printf 'bump: major\n### Changed\n- x\n### Do by hand\n- run y\n' > "$T/b/release/notes/a.md"; run "$T/b/release/assemble"
[ "$RC" = 0 ] && [ "$(cat "$T/b/VERSION")" = 2.0.0 ] && ok || bad "major bump"
run "$T/b/release/assemble" --date nonsense
[ "$RC" = 2 ] && ok || bad "bad date is a usage error"

# Links are refused before anything is written: CHANGELOG.md, VERSION or a note pointing elsewhere.
mk; printf 'bump: patch\n### Fixed\n- x\n' > "$T/b/release/notes/a.md"; printf 'keep\n' > "$T/target"
rm "$T/b/CHANGELOG.md"; ln -s "$T/target" "$T/b/CHANGELOG.md"; run "$T/b/release/assemble"
[ "$RC" = 1 ] && [ "$(cat "$T/target")" = keep ] && [ "$(cat "$T/b/VERSION")" = 1.5.0 ] && ok || bad "a linked CHANGELOG.md is refused"
mk; printf 'bump: patch\n### Fixed\n- x\n' > "$T/b/release/notes/a.md"; rm "$T/b/VERSION"; printf '1.5.0\n' > "$T/target"; ln -s "$T/target" "$T/b/VERSION"
run "$T/b/release/assemble"; [ "$RC" = 1 ] && [ "$(cat "$T/target")" = 1.5.0 ] && ok || bad "a linked VERSION is refused"
mk; printf 'bump: patch\n### Fixed\n- x\n' > "$T/note"; ln -s "$T/note" "$T/b/release/notes/a.md"
run "$T/b/release/assemble"; [ "$RC" = 1 ] && [ -f "$T/note" ] && [ "$(cat "$T/b/VERSION")" = 1.5.0 ] && ok || bad "a linked note is refused"

echo "release/assemble tests: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
