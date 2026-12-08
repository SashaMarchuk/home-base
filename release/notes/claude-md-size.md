bump: patch
### Fixed
- The base block of `CLAUDE.md` grows by 6 bytes in 1.8.x, not 37, so a home near the 16 KiB limit still passes `scripts/checks/run` (the `todo` skill stays listed under "How to work"; `scripts/home-due` is described in its own header and the README).
