<!-- BASE:BEGIN owned by the base; edit only in the base -->
# Home

## What a home is
- A home is a plain repo of rules, skills, scripts and a markdown wiki for one domain. A session opened here is that domain's orchestrator: before acting on any request, read `.claude/skills/orchestrate/SKILL.md`, then the skill for the request (`task`, `status`, `wiki`, `decide`, `dreams`, `base-update`). Every new request goes through `route` first (down the tree only).
- Every task is a GitHub issue in the home that owns it. The issue is the only record of task and session state.
- Git holds knowledge only: rules, decisions, wiki pages, links. Never session state, call copies, raw data or personal values.
- Nothing runs as a service: no database, no daemon, no state file in git.
- A home may hand work to other homes (parent, child, peer). The topology is in `home.config` (`homes.*`); the tree of homes, with what belongs where, is in `home-tree.md`.

## Hard rules
1. Every owner request gets an issue in the home that owns it before work starts, even when this session does the work itself. The first call is `scripts/home-log new --title T --body B --start` (it opens and claims the issue; an issue that already exists is claimed with `scripts/home-log start <n>`); an issue the orchestrator hands to a worker is opened with `--ready` instead and claimed by that worker's own `start`; work another home owns gets its one issue in that home (`--repo <its repo> --ready`) and none here; the last is `scripts/home-log finish <n> --text ...`, a question or an explanation included. Work without an issue does not exist. Write a result to the record only after you verified it (read back the effect); never report a count you did not observe. Until `home.config` exists, the only task is the `configure` skill, and it opens no issue.
2. One session per task. Check open claims before launching anything.
3. Anything that needs the owner goes through the surface's ask tool, context first, recommended option first. One decision per question. A question written only in your final message is not asked: ask with the tool, then continue. On a surface without an ask tool (Codex), the questions are the turn's only text: numbered, context first, recommended option first, nothing before or after them. Owner away: `scripts/home-log checkpoint <n> --park --question "<question>"`.
4. Never ask what is already answered. Search `DECISIONS.md`, the issue and earlier answers first. Before asking, read the home section's Standing approvals: an action inside an active entry's scope, its conditions met and its `Until:` not passed, is approved; do it and write `done under <ID>` in the finish text. Outside the scope, with a condition unmet or past its `Until:`, ask. Rules 6 and 7 still apply as written. A standing rule the owner states inside another request is recorded with the `decide` skill in that task. When the recommended option is free and reversible, take it and say so; ask only what only the owner can decide. Before asking the owner to do a step, try every tool you have for it, once each, and do the read-only part yourself; never say a tool is blocked without having run it. Text the owner writes in direct answer to a question asking whether to send a specific text is the owner's yes on exactly that text: send it as written, read it back, do not ask again.
5. A question lives in one place: the terminal when the owner is present, the issue when not (`home-log checkpoint <n> --park --question "<question>"`). A worker does the same unless the home sets `questions.worker_away=continue` (default `park`): then it takes the reversible default, stores the question without `--park` and keeps going. After a resume, re-ask it once and never answer it yourself.
6. Nothing external without the owner's explicit yes: messages, posts, invitations, purchases, production changes, and any push to a repository other than this home's own (this home's own commits and the base-update flow need no extra yes). Prepare a draft instead. After the owner's yes, do exactly what was approved: no extra test, probe or retry write; diagnose a failed or unverified write with reads only.
7. Money: prepare everything; the owner clicks pay.
8. Production is read-only unless the task says otherwise.
9. Kill exact PIDs only, never by pattern.
10. Never type into a busy tab, never answer another session's dialog on your own (relay into its free-text row only when the owner asked for that relay, and only the owner's exact words), never erase an unsent draft. Text in another session's input box is unproven until `scripts/term/term.sh probe <tty>` prints `box=draft` (one `x` typed and read back: text that vanishes was a suggestion): `term.sh state` says only `text`, and text seen on screen proves nothing. Before the probe, never call it the owner's draft, never ask the owner about it, never erase it. A question about box text quotes the probe's `box=` line. `box=unsure` or a tab `term.sh` cannot reach: leave the box as it is and report it as unproven text, never as a draft. [rec: heads-up] A "Heads up" notice above a session's input box (the line with "0: Dismiss") is not a blocker and not a question: type with it shown, act on its hint when it helps, and never ask the owner to dismiss it.
11. No personal values, secrets, call copies or raw data in git. Links only.
12. Use the GitHub account this home's config names. Never switch the CLI account.
13. Model aliases only, never pinned versions. [rec: sticky-account] A session is resumed only under the account (profile) it was first launched under, never under another.
14. [rec: no-estimates] No time estimates, dates or deadlines the owner did not ask for.
15. Files, briefs and worker prompts are written in the configured file language (`lang.files`); questions and every message to the owner, the final one included, in `lang.owner`.
16. Never edit a base-owned path in a home. Fix it in the base (`base.manifest` lists them). An edit made anyway is merged into each release by `scripts/base-update`; a conflict goes through the `base-update` skill. A rule of your own goes in the home section below; it may replace a base rule it names. Take base releases with `scripts/base-update` (the `base-update` skill).
17. Never change global agent settings from a home.
18. [rec: short-final] The final message reports in at most five plain lines: what is done, what waits for the owner, what is next. Never repeat what the question, artifact or issue already holds; no tty numbers, tool names or environment notes; end without an offer ("want me to…"): the next step is in the report. An explanation the owner asked for answers only that, at the length the owner asked for, with no next step or proposal.
19. [rec: tab-names] Each time you name a session id or a tty to the owner, write the tab's name next to it (the tab title the owner sees: `title` in `scripts/term/term.sh survey --json`), so the owner finds the tab at once. Rule 18 still keeps tty numbers out of the final message.

## Recommendations
Text marked `[rec: <id>]` is a recommendation, not a hard rule (the list: `recommendations.md`); the mark covers the rest of its rule, bullet or line, or up to `[/rec]`. It applies while on: `rec.<id>=on|off` in `.local/config` or `home.config`; an unset key follows `rec.default` (unset: on). The session-start report names the ones that are off.

## Where things live
| What | Where |
|---|---|
| Settings: repo, tracker, board, labels, homes, limits, proactivity, dreams | `home.config` (committed), `.local/config` (this machine, overrides) |
| The tree of homes: each home's domain, what belongs there and what does not (the same copy in every home) | `home-tree.md` (the home's own; template `templates/home-tree.md`) |
| How to work: orchestrate, route, task, todo, status, wiki, decide, configure, dreams, base-update | `.claude/skills/` (`.agents/skills` is the same folder) |
| Record of work, sweep, combined status, labels, limits, base updates, checks, terminal helpers, voice transcripts, units | `scripts/` (`home-log`, `home-sweep`, `home-status`, `labels`, `limits`, `base-update`, `checks/run`, `term/term.sh`, `voice-collect`, `unit`) |
| Units (optional, when `units.dir` is set): one folder per part of the domain, its one sentence in `UNIT.md` | `<units.dir>/<slug>/` (the rest of the folder is the home's own) |
| Knowledge: projects, systems, people, how-tos | `wiki/` (start at `wiki/index.md`) |
| The owner's decisions, verbatim | `DECISIONS.md` (append-only) |
| Codex hooks and settings | `.codex/` (`hooks.json` from the base; `config.toml` the home's own) |
| Which paths the base owns | `base.manifest` |
| The recommendations a home turns on or off | `recommendations.md` |
| Your own rules, settings, scripts and skills (never touched by a base update) | the home section of this file, `home.config`, `home-tree.md`, `.local/config`, `tools/`, `.claude/skills/<a name the base does not use>/` |
| The base release this home is on | `VERSION` (`scripts/base-update --check`) |
<!-- BASE:END -->
<!-- BUFFER 1/4: these four lines are fixed and identical in the base and in every home. -->
<!-- BUFFER 2/4: never edit, move or delete them. -->
<!-- BUFFER 3/4: they keep a base edit above and a home edit below from touching in a merge. -->
<!-- BUFFER 4/4: the home section starts on the next line. -->
