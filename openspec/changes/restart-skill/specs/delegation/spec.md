## ADDED Requirements

### Requirement: HOME-548 A restart loses no scheduled task and doubles none
The `restart` skill SHALL have the restarted session write a handoff file under `.local/handoff/` that lists every scheduled task verbatim, its watches, its peers and its open questions. It SHALL open the new session under the same profile, without binding it to the restart issue, and hand the issue over with `home-log checkpoint --handed`. The new session SHALL create only the scheduled tasks CronList does not show, delete twins, compare CronList with the handoff, finish the issue, and close the old tab only through `term.sh close --stop-tasks`, after checking that the old session id still runs on that tty.

#### Scenario: A restart of an orchestrator with two crons
- **WHEN** an orchestrator with two crons and a monitor runs the restart skill
- **THEN** the new session holds the same two crons once each, and the old tab is closed with its crons stopped

#### Scenario: The old tty now runs another session
- **WHEN** survey no longer shows the old session id on the old tty
- **THEN** the new session closes nothing and tells the owner
