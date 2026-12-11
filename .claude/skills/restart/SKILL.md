---
name: restart
description: Restart an orchestrator (or any long session) in a fresh session with nothing lost. It writes a short handoff file, carries over every scheduled task and watch, tells peers the new address, then closes the old tab. Use when the owner says "restart the orchestrator", "restart this session", "fresh session", "перезапусти оркестратор", or a session has compacted many times.
---

# restart

This follows the `handoff` idea (Matt Pocock): write only what the next session needs. Issues, PRs and wiki pages are linked, never copied. A long-running session also holds things outside its text: scheduled tasks, watches, and peers that know its address. This skill carries those over too.

**Who runs it.** The session being restarted, because only it knows its crons, watches and open questions. To restart another session, ask that session to run this skill: `scripts/term/term.sh send <tty> "Run the restart skill."` or a message to its socket. Never write another session's handoff for it.

**Who closes the old tab.** The new session, with `term.sh close`, because a session never closes itself. So a main orchestrator needs no extra helper session: the fresh session is the helper.

## 1. The issue
Open it per rule 1: `scripts/home-log new --title "Restart <role> session «<tab title>»" --body "<the owner's words>" --start`. Its number is `<n>` below.

## 2. Collect (read only)
- **This tab.** Run `scripts/term/term.sh survey --json`. The line with `"caller": true` gives the tty, the session id, the pid, the tab title, the resume line and the recorded issue. A line with `"registered": false` or `"adopted": true` (the owner's own tab) means the new session closes it with `--adopt`.
- **Scheduled tasks.** Claude Code: `CronList`. For each job, write the cron expression, recurring or once, and the prompt verbatim. If CronList shortens a prompt, take it from your own `CronCreate` call. Codex has no scheduled tasks.
- **Watches and loops.** Monitors, background shells and subagents, and `/loop` or wakeup prompts that this session started. For each one: what it watches, and the exact command or prompt that re-arms it.
- **Peers.** Every live session that reaches this one by its address: a socket (`uds:/tmp/cc-socks/<pid>.sock`), or this tty named in its brief. Take them from `survey --json` and from the issues this session handed out. The address changes with the new process.
- **Open questions** to the owner, verbatim, each with its issue.

## 3. Write the handoff
Write it to `.local/handoff/<UTC time YYYYMMDDTHHMMSSZ>-<first 8 of the session id>.md`. `.local/` is not in git, and a reboot keeps it. Keep it short. No secrets and no personal values (rule 11). Use these headings, in this order, and write "None" under an empty one, so "none" never reads as "forgot":

```
# Handoff <time>
Old session: <id> on <tty> «<tab title>», pid <pid>; restart issue <repo>#<n>
nonce: <8 random hex>
## What this session is
## State
## Open questions for the owner
## Scheduled tasks
- `<cron>` | recurring | prompt: <verbatim>
## Watches and loops
## Peers to tell the new address
## Next step
## Suggested skills
## Arrived after the handoff
```

"Arrived after the handoff" stays the last heading: lines that arrive later are appended at the end of the file.

## 4. Open the fresh session
- **The same account.** The new session must run under the old one's profile (rule 13). Compare the old resume line, or the folder of its session file, with `launch.profile.<role>` in `.local/config`. If they differ, set that key to the old profile first.
- Run `scripts/term/term.sh open <home folder> --role <role> --brief-file <brief file>`. Do not pass `--issue`, because the new tab must not be bound to the restart issue. The first field printed is the new session id. Write the brief file in the scratch folder:

```
You replace session <old id> on <old tty> «<title>». Read <handoff path> fully first.
1. scripts/home-log start <n>. If it says "already claimed", the old session has not handed the issue over yet: wait 20 seconds and retry, for 2 minutes at most.
2. Run CronList. Create each scheduled task of the handoff that is not listed yet, with the same cron, the same recurring flag and the same prompt. Delete any job listed twice. Run CronList again and compare it line by line with the handoff.
3. Re-arm each watch and loop of the handoff.
4. Send each peer of the handoff one line with your new address.
5. scripts/home-log finish <n> --text "<the CronList comparison; the watches re-armed; the peers told>"
6. Check that `scripts/term/term.sh survey --json` still shows session <old id> on <old tty>. If it does not, stop and tell the owner.
   Then run: scripts/term/term.sh close <old tty> --issue <n> --stop-tasks [--adopt]
   This ends the old session together with its own copies of the crons. The old session's crons may still start turns. If close says a turn is running, or the box could not be read back or proven empty (box=unsure), wait 15 seconds and retry, for 3 minutes at most. If close refuses for any other reason, or still refuses after 3 minutes, leave the tab, write why on issue <n>, and tell the owner.
7. Read the handoff's "Arrived after the handoff" section again and act on it.
8. Continue as the session described in "What this session is".
```

- If the old tab is bound to another unfinished issue (`issue` in its survey line), close will refuse. Say so in step 6 of the brief.
- `term.sh open` is refused from a Codex session. There, print the brief, and the owner or a Claude Code orchestrator opens the new session with it.

## 5. Hand over and stop
- Run `scripts/home-log checkpoint <n> --handed <new session id> --text "handoff <path>"`.
- After that, start no new work. Until the close, a cron firing or a message arriving is only appended, as one line, under "Arrived after the handoff". Then end the turn at once with an empty box, so the close can pass.
- If issue `<n>` has no final record after the new session's first turns, check that tab (`term.sh state <tty>`) and tell the owner. Never close the new session from here.

## Checks
- After the restart, the scheduled tasks equal the handoff list, each one once. A `--resume` after a crash can bring back old crons (home#212). "Exit and stop tasks" removes them for good. Step 2 of the brief drops any twins.
- The old tab is closed through `term.sh close` and never with a kill.
- When you write a handoff, delete handoff files older than 30 days.
