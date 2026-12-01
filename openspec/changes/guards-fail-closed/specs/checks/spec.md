## ADDED Requirements

### Requirement: HOME-494 Guards fail closed when they cannot read the call
The bash guard, the sensitive-value guard and the Codex pre-tool dispatcher SHALL refuse the tool call with exit 2 and a reason when `jq` is not installed or the hook input is not valid JSON. A valid payload with no command SHALL still pass.

#### Scenario: No jq on the machine
- **WHEN** `jq` is not on the `PATH` and a session runs any shell command or writes a file
- **THEN** the guard exits 2 and the reason says to install `jq`

#### Scenario: Input that is not JSON
- **WHEN** the hook receives input that `jq` cannot parse
- **THEN** the guard exits 2

#### Scenario: Valid input without a command
- **WHEN** the bash guard receives `{}`
- **THEN** it exits 0, as before
