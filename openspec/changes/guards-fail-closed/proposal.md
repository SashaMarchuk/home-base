## Why
The pre-tool guards (`bash-guard`, `sensitive-guard` and the Codex dispatcher `codex-pre-tool`) read the hook input with `jq`. On a machine without `jq` (Git for Windows ships none) the command they read was empty, so every guard exited 0 and let everything through: a pattern kill passed without `jq` and was blocked with it. Input that `jq` cannot parse was let through the same way. Found by the shared-home audit and confirmed again by the 30.11 audit in every home and on every base branch.

## What Changes
- New HOME-494: each guard refuses (exit 2, a reason that names `jq`) when `jq` is not installed, and refuses input it cannot read as JSON. A payload that is valid JSON with no command still passes, as before.
- Tests run each guard with a `PATH` that hides `jq` and with input that is not JSON; they fail on the old code.

## Impact
- `scripts/hooks/bash-guard`, `scripts/hooks/sensitive-guard`, `scripts/hooks/codex-pre-tool`; `scripts/tests/run.sh` (guards group).
- A machine without `jq` now has every shell command and every file write refused until `jq` is installed. That is the intent: a guard that cannot read is not a guard.
- No new dependency (`jq` was already required), no new key.
