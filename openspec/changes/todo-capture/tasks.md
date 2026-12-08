## 1. Build
- [x] 1.1 `home-log new --due` (real date check, Due line first, ready when the date has come), with tests
- [x] 1.2 `scripts/home-due [--apply]`: due, no-status and bad-date findings; idempotent apply; exit 6 on a GitHub error; with tests
- [x] 1.3 Label `todo` in `scripts/labels`
- [x] 1.4 Session start prints the due list with its own time limit; the daily workflow runs `--apply`
- [x] 1.5 `todo` skill; orchestrate queue step runs `--apply`; `task` trigger narrowed; manifest; `CLAUDE.md` base block; README
