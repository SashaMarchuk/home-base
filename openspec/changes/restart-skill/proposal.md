## Why
The owner restarts orchestrators from time to time, after they have compacted many times. Nothing may be lost: the key state, every cron job, process watches and the peers that know the session's address (home#212). A fresh session must not double its crons. A `claude --resume` after a crash brings the old crons back next to re-created ones. A session that exits with "Exit and stop tasks" brings none back. Both were seen on 11.12 and 12.12.

## What Changes
- New HOME-548: the `restart` skill. It follows Matt Pocock's `handoff` skill.
  - The session being restarted writes `.local/handoff/<time>-<id>.md`. It holds the state, the open questions, every scheduled task verbatim, the watches, the peers to tell, and a section for what arrives after the handoff.
  - It opens a fresh session through `term.sh open` (same profile, not bound to the restart issue) and hands the issue over with `home-log checkpoint --handed`. After that it starts no new work.
  - The new session claims the issue and re-creates only the missing crons, comparing CronList with the handoff line by line. It re-arms watches, tells peers its address and finishes the issue.
  - It then checks that the old session still runs on that tty and closes it with `term.sh close --stop-tasks`, so the old copies of the crons end with it.
- The orchestrate skill and CLAUDE.md point to it.

## Impact
- `.claude/skills/restart/SKILL.md` (new; `base.manifest` lists it), `.claude/skills/orchestrate/SKILL.md`, `CLAUDE.md`.
- Needs `term.sh close --stop-tasks` (HOME-545).
