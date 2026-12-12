# Changelog

Every release of the base, newest first. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the versions follow [Semantic Versioning](https://semver.org/): a major release asks you to do something by hand and says what under "Do by hand".

Take a release into your home with `scripts/base-update` (see "Take base updates" in the README).

## [1.16.1] - 2026-12-12

### Changed
- The README opens with a short first screen: one sentence, a checks badge, a diagram, a three-step quickstart, a Claude Code / Codex table and a glossary. The long reference parts fold open on click. New base-only files: `CONTRIBUTING.md`, `SECURITY.md` and the social preview image `docs/social-preview.png`. Homes get nothing new.

## [1.16.0] - 2026-12-12

### Changed
- The repo is renamed from `home-base` to `open-home`. GitHub redirects the old web links, clones, `git fetch` and the API, so nothing breaks and nothing must be done by hand. Optional: point a home at the new name with `git remote set-url base <the open-home URL>` and the same URL as `base.url` in `home.config`. The README, LICENSE, examples and tests use the new name.

## [1.15.0] - 2026-12-12

### Added
- The `restart` skill: restart an orchestrator in a fresh session with nothing lost. A short handoff, every cron re-created once, watches re-armed and peers told the new address; the new session then closes the old tab (HOME-548).

## [1.14.0] - 2026-12-12

### Added
- `term.sh close --stop-tasks`: ends a finished session together with its crons, shells and monitors. Without it, close answers Claude Code's exit dialog with "Stay" and names what still runs (HOME-545).
- `term.close.pass_work`: background work that may stop with a finished session. The default is a passive artifact monitor, so a tab that published an artifact closes after the read answer (HOME-545, HOME-546).

### Fixed
- close no longer leaves Claude Code's "Background work is running" dialog open and waits on a process that cannot end; freeze keeps such a tab (`kept:background`), since a resume does not bring stopped crons back (HOME-545).
- A Codex tab gets its thread id even though Codex runs the session-start hook with no tab: from the one thread of its folder whose title the tab shows (HOME-547).

## [1.13.0] - 2026-12-11

### Added
- Session layout per place: `term.layout`, `term.role.<role>.layout` and `term.group.<g>.layout` in `.local/config`. A value is `tabs`, or `grid:<C>x<R>` for panes of one tab, filled row by row, with the next tab when a tab is full. Open, resume, reopen, thaw and regroup place sessions by it (HOME-540, HOME-541; home#219).
- `term.order=open|home-first|tree`: reopen and thaw launch in the order of the homes tree (`home-tree.md`), and tabs are sorted by it (HOME-542).
- regroup moves one pane out of a split tab, and into its place's grid (HOME-543). `iterm-move.py --pane`, `scripts/term/iterm-layout.py`.

### Changed
- The default layout is `grid:4x2`: up to 8 sessions of a place on one screen, then the next tab. `term.layout=tabs` keeps the old behaviour. A new window for a grid fills the screen. A session with no place is tagged `general` (HOME-544).

### Fixed
- A tab created a moment ago is tagged with its place again after a short wait, instead of being left untagged (iTerm2 lists it only after a delay).

## [1.12.1] - 2026-12-11

### Fixed
- A generic name recorded for a session ("Chat", the command's or a shell's name) no longer names its tab: an orchestrator gets its default name `Orchestrator · <home>` again, an adopted tab none. Seen live after 1.12.0: the home orchestrator's entry held "Chat" (HOME-539).

## [1.12.0] - 2026-12-11

### Added
- Every session open names its window and tab: open, resume, reopen and thaw set the window's title to its group's name (`term.group.<g>.title` in `.local/config`, or the role's window name) and fix a wrong one; the tab shows the session's name, set by a one-shot check only when the agent does not show it (a resumed tab that shows "Chat"). Through the iTerm2 Python API (`term.iterm_python`), typing nothing, no daemon (HOME-535, HOME-536).
- A group with no title is named once by the cheapest model of `launch.command` (`scripts/term/name-window`; `term.name_window` names another command, `off` none) and the name is kept in `.local/window-titles.json` (HOME-537).
- `term.sh names [--dry-run]` checks and fixes the names of this home's live tabs and their windows; `regroup` runs it after its moves (HOME-538).
- `adopt` keeps a tab's own title as its name, so `reopen` brings it back under that name (HOME-539).

### Changed
- `survey --json` gives a title set on the tab as the tab's title.

## [1.11.0] - 2026-12-10

### Added
- The owner's read answer closes a finished session by itself: a new hook (`scripts/hooks/close-signal`, Claude Code and Codex) marks the session when the owner picks or types the read word after the run's final record, and at the end of that turn starts a one-shot `term.sh autoclose` that closes the tab through `close` (every check, the box probe). No daemon, nothing for the model to remember. Codex runs its hooks in a background app-server with no tab, so for Codex the closer finds the one Codex tab in that folder whose screen shows both the thread's name and the turn's last reply, and never relabels a tab recorded for another thread. A prompt after the read answer cancels the closer (HOME-530, HOME-532).
- `home-log finish` records the time of the final record in `.local/finished/<run>` (HOME-531).
- `term.sh open` gives Claude Code workers in any folder the close-signal hooks through `--settings` (HOME-533).
- `term.sh finished --json` gives `minutes` since the session's status changed; the orchestrator escalates a tab blocked for `term.escalate_after` minutes (HOME-534).
- Sessions the owner opens by hand in the home get the hook once `.claude/settings.json` holds the new `PostToolUse`, `UserPromptSubmit` and `Stop` entries of `templates/settings.json` (base-update names the change; without them those tabs keep the orchestrator's `finished --probe` path). Codex asks once per home to trust the two new hooks ("Hooks need review").

### Fixed
- `adopt` (and park or close with `--adopt`) records a session started with `--resume <id> --fork-session` under its new id from the session file, not the id it was forked from.
- A screen read that iTerm2's AppleScript fails once while it redraws is read once more before the tab counts as gone, so a probe no longer leaves its `x` behind on that error.

## [1.10.1] - 2026-12-10

### Fixed
- Rule 10 in `CLAUDE.md` says the box-probe rule in one sentence; the detail stays in the orchestrate skill. 1.10.0 grew the base block by 550 bytes and pushed a full home's `CLAUDE.md` over the 16 KiB check (HOME-522).

## [1.10.0] - 2026-12-10

### Added
- `term.sh finished --probe`: a finished tab whose only doubt is text in its box gets the box probe, so a Claude Code suggestion reads `closable` (was `unsure:box`) and a real draft `keep:draft`; plain `finished` stays read only. The orchestrate skill runs `finished --probe` (HOME-525).

### Changed
- `term.sh state` prints `text` instead of `draft` for text in a session's input box: only `term.sh probe` (one `x` typed and read back) may call it a draft. Rule 10 and the orchestrate skill: no question to the owner and no erase over box text before the probe; `box=unsure` stays unproven text (HOME-522).

### Fixed
- `term.sh probe` prints `box=unsure` on every refusal, and `freeze` reports an unproven box as `kept:unsure`, not `kept:draft` (HOME-522).

## [1.9.0] - 2026-12-09

### Added
- `term.sh probe <target>`: types one `x` into a tab's input box, reads it back and says what the box held: `box=empty`, `suggestion`, `draft` or `unsure` (home#188).
- Every probe is written to `.local/box-log.jsonl`, and a draft's text to `.local/drafts/`, so you always know what a closed tab's box held. `close` and `park` print `box=...`, and `park` writes it to the issue (home#188).
- Tabs carry their place: `term.sh open`, `resume`, `thaw` and `reopen` tag each new iTerm2 tab with its place (a session variable, nothing is typed), and every home reads it. An orchestrator another home opened now counts as an orchestrator, not by its folder (HOME-507).
- `term.sh regroup` moves tabs into their group's window when `term.iterm_python` in `.local/config` names a Python with the `iterm2` module (iTerm2's Python API on). It reads each tab first and never moves a busy tab, one with background work or a draft. `--all` also sorts tabs this home did not open. Without the key it prints the plan as before (HOME-508).
- Layout keys: `term.role.orchestrator.first=on` puts an orchestrator first in its group's window; `term.classify=<command>` picks the group of a folder no group names (any wrong answer keeps `general`) (HOME-509).

### Changed
- `send`, `close`, `park` and `freeze` probe the box every time, an empty box too. A draft, or a box that does not read back as expected, refuses with exit 3 and prints `draft: <text>`; the backspace is typed only when the `x` was seen (home#188).
- `term.sh state` exits 3 when it prints `draft`, so `state && close` never runs past text in the box (home#188).

### Fixed
- Codex tabs: a running Codex turn shows no marker on screen, so the box probe now reads the thread's rollout log and types nothing while a turn runs or when that log cannot be read (home#188).
- `park` with a dialog open probes the box under the dialog after the Esc; a draft there keeps the session (home#188).
- Codex tabs: the input box (`›`) and Codex dialogs (`enter confirm · esc skip`) are read; before, every Codex box read as missing. A Claude Code draft taller than its box (`↑ N more`) reads as text, not as no box (home#188).

## [1.8.1] - 2026-12-09

### Fixed
- The base block of `CLAUDE.md` grows by 6 bytes in 1.8.x, not 37, so a home near the 16 KiB limit still passes `scripts/checks/run` (the `todo` skill stays listed under "How to work"; `scripts/home-due` is described in its own header and the README).

## [1.8.0] - 2026-12-09

### Added
- TODO capture: the `todo` skill saves a "for later" item at once (label `todo`, optional `Due:` date) and asks only after the save (HOME-507).
- `scripts/home-log new --due YYYY-MM-DD` writes the Due line; a date already come opens the issue as ready (HOME-508).
- `scripts/home-due [--apply]` brings TODOs back on their date and reports captures with no status or a bad date; session start shows the list, the orchestrator's queue step and the daily `home-sweep` workflow move them to ready (HOME-509, HOME-510).
- `scripts/labels` makes the label `todo`; run it once after the update.

### Changed
- The `task` skill no longer triggers on "remember to do X": a quick capture is the `todo` skill.

## [1.7.1] - 2026-12-06

### Fixed
- `term.sh send --relay` names a checkbox dialog (a question with several choices, rows like `1. [ ] Apple`): it says only the owner answers it, in that tab, and types nothing. Before, it said the dialog had no free-text row. It still never picks a listed option (home#159).

## [1.7.0] - 2026-12-06

### Added
- Units, optional and off until `home.config` holds `units.dir=units`: parts of a home's domain, one folder each, `<units.dir>/<slug>/UNIT.md` holding one sentence of what the unit is and what belongs to it. `scripts/unit new <slug> [--from <folder>]` makes one (copying a template folder of the home's own) and `scripts/unit list` prints each with its sentence. `scripts/home-log new --unit <slug>` labels the task `unit:<slug>` (the label is made when missing), `scripts/home-status --by-unit` groups the open issues by unit, and the `route` skill picks the unit of a request that stays in this home from the sentences. The base reads nothing else in a unit's folder: people, channels or checklists belong to a home's own template (HOME-503, HOME-504, HOME-505, HOME-506).

## [1.6.0] - 2026-12-02

### Added
- `scripts/base-update` merges this home's edits to base-owned files into each release instead of replacing them (three-way: the release you were on, the new one, your file). A clean merge is committed with the release and listed. On a conflict the commit holds the release's file, the working tree holds the merge with markers (`<<<<<<< release vB`, `||||||| base vA`, `>>>>>>> this home`), the files are listed and the exit is 4. An edit to code (a script, a hook or its template, a CI workflow, an executable file) is never kept on its own: the release's file stays, and the merge waits for the owner's review in `.local/base-update/review-<release>/`, not executable (listed under `HELD`), and the update commit runs no commit hook; the `base-update` skill resolves them and asks the owner only when the two changes contradict or the file is a guard or a hard rule. A copy of every edit is still saved in `.local/base-update/`. `scripts/checks/run` fails while a marker is left (HOME-499).
- Recommendations: `recommendations.md` lists 12 habits of work (the short final message, tab titles next to ids, the "Heads up" notice, no time estimates, the sticky account, re-checks of an owner action, review pages, the voice transcript check, Codex as an equal executor, caffeinate, the finished-tab subagents, a PR carried until green). Each is marked `[rec: <id>]` where it is written and applies only while on: `rec.<id>=on|off`, else `rec.default`, else on. The session-start report names the ones that are off (HOME-501).
- `configure` asks a new home which habits it wants and turns on only those: `rec.default=off` and `rec.<id>=on` per pick, answer key `rec.on` (HOME-502).
- Base maintainers: each change writes its own note in `release/notes/`; `release/assemble` makes the version and the changelog section at release time, so parallel changes no longer conflict on `VERSION` and `CHANGELOG.md` (HOME-500).

### Changed
- `CLAUDE.md` base block: rules 10, 13, 14, 18 and 19 keep their numbers; their habit parts are marked as recommendations, and rule 16 says an edit to a base-owned file is merged, not removed. A home with no `rec.*` key keeps every habit on, so nothing changes for it.
- The merge of your edits starts with the update after this one, because the update to this release runs your current command. To merge at once, run the release's own command: `git fetch base 'refs/tags/v1.6.0:refs/base-tags/v1.6.0' && bash <(git show refs/base-tags/v1.6.0:scripts/base-update) 1.6.0`.
- Test fixtures use neutral names.

## [1.5.0] - 2026-12-02

### Added
- Terminal helpers: a tmux pane is a tab. `term.sh open --tmux` starts a session in a detached tmux session named `<home folder>-<issue>` and records it like any tab; `screen`, `state`, `send`, `park`, `close`, `finished` and `survey` work on a pane by its tty, and its title is the tmux session name. A tmux pane starts with a clean login environment, and `resume`, `thaw` and `reopen` bring such a session back into tmux. Orchestrators that run workers while the owner is away can now close and park them through `term.sh`; a raw kill of such a worker made the bash guard ask the owner (HOME-496).
- `close` and `park` stop the session's own helpers after the session has exited: processes below it that match the new key `term.helpers_re` (default `playwright|mcp|modelcontextprotocol`; empty turns it off) and their children, such as a Playwright MCP server and its browser. Each by exact PID and only while its command line is unchanged; the session's own process is still never signalled (HOME-498, HOME-062).
- OpenSpec change `close-without-prompt`.

### Changed
- `close` and `park` refuse the session that runs the call: an orchestrator never closes or parks itself (HOME-497). `park`, like `close`, needs `--adopt` on a tab recorded as the owner's own. `--timeout` of `close`, `park` and `send`, and `park --issue`, take a plain number only.
- The orchestrate skill: close and park only through `term.sh`, never with a raw kill or `tmux kill-session`; start a worker that runs while the owner is away with `term.sh open --tmux`; write a brief with the file tool, not a shell heredoc (the bash guard reads heredoc text as commands).

### Fixed
- A Claude Code notice with options ("Enter to confirm · Esc to close", such as the autocompact announcement) now reads as a dialog: `state` prints `dialog`, and `close`, `park` and `send` treat it like a question. Before, it read as a draft, and `close` would have typed a probe key into it.

## [1.4.3] - 2026-11-30

### Fixed
- The guards no longer let everything through when `jq` is missing. `bash-guard`, `sensitive-guard` and the Codex dispatcher `codex-pre-tool` read the tool call with `jq`; without it they read nothing and exited 0. They now refuse (exit 2, "install jq") when `jq` is missing and when the input is not JSON; tests hide `jq` from the `PATH` (HOME-494).

## [1.4.2] - 2026-11-30

### Fixed
- `scripts/voice-collect` reads the voice format Codex writes today: `realtime_item` frames with the `voice_transcript` channel (it read only `transcript_segment` lines, which no real rollout holds, and returned "no transcript segment"). It reads zstd-compressed rollouts (`.jsonl.zst`, which Codex makes of older ones; before, it stopped with a UnicodeDecodeError), with Python's `compression.zstd` (3.14+) or the `zstd` command. It also reads the owner's typed turns, keeps the older segments, shows each turn's rollout ordinals (`#n`) and counts the owner's and the interviewer's lines per source (HOME-450).
- It fails loudly (exit 5, the transcript still written, the cases listed at its end) on a broken line, a line shape it does not know, or a text the voice layer handed the agent that is not in the owner's voice lines; exit 4 says why there is no owner text (HOME-492).

### Changed
- Orchestrate section 9: an agent checks every voice transcript against the raw rollout, in chunks, before any answer is matched; the collect step reads only a checked transcript (HOME-493). The transcript lines now read `**[hh:mm:ss] Me** #n: text`.
- Orchestrate section 9: every interview prompt tells the interviewer to ask one decision per turn, give each spoken item its own context, say which item and option each answer maps to (asking when unsure), and end with a check that every item got an answer (HOME-495).
- OpenSpec change `voice-frames`.

## [1.4.1] - 2026-11-27

### Fixed
- `term.sh survey --json` gave every tab an empty `title` on a real iTerm2: inside the tell block, AppleScript reads `tab` as iTerm2's tab class and wrote the word "tab" instead of a tab character. The separator is now set before the block. A new AppleScript check fails on a block that joins text with a bare `tab` (HOME-490).

## [1.4.0] - 2026-11-27

### Changed
- Terminal helpers: a "Heads up" notice above a session's input box (the line with "0: Dismiss") is no longer a blocker. `term.sh state` reports the state under it (the word `headsup` is gone), `send`, `park`, `close` and `freeze` type with it shown and never press 0, and `finished` judges the box under it (`unsure:notice` is gone). A text that starts with a digit gets one leading space while a notice shows, so the notice never takes that key (HOME-489).
- `term.sh regroup --dry-run` also plans a tab out of a window it shares with live sessions of another group or place, to a new window (HOME-491).
- `CLAUDE.md` base block: rule 10 says orchestrators never ask the owner to dismiss a notice; new rule 19: the tab's name goes next to each session id or tty named to the owner. The orchestrate and status skills say the same and how an orchestrator gets its name.

### Added
- `term.sh survey --json` gives each tab its `title`: the tab title the owner sees, without the status glyph and " (claude)". For display only, never a target (HOME-490).
- OpenSpec change `notice-and-tab-titles`.

## [1.3.0] - 2026-11-26

### Added
- Terminal helpers: every Claude Code session that `open`, `resume`, `thaw` or `reopen` starts gets a clear name with `--name`: `Orchestrator · <home>` for an orchestrator, `<home> #<issue>` for a worker, or the text of the new `open --name`. Claude Code shows it in the prompt box, the `/resume` picker and the tab title. Adopted tabs keep their own name. Resume lines in issues and freeze snapshots do not change (HOME-487).
- `term.role.<role>.window=<name>` in `.local/config`: every session of that role opens in one window of its own, for example all home orchestrators in an "Orchestrators" window. The tab's group (freeze record, thaw order, selectors) stays as before; `survey --json` shows the `place` (HOME-488).
- OpenSpec change `session-names`.

## [1.2.1] - 2026-11-25

### Fixed
- Wording only, no rule changed: the orchestrate skill and the route skill's description say what routing reads (`home-tree.md`, `home.config` and, when needed, the `## This home` section of a home below); `templates/home.config`, this changelog and the `route-skill` proposal say that with a tree, topics are only hints.
- The 1.2.0 notes leave out one change: without `home-tree.md`, the topics of a `role=parent` or `role=peer` home no longer route a request there. A child asked for its parent's or a peer's work names that home and opens no issue there; the owner may still pick the peer hand-off.

## [1.2.0] - 2026-11-25

### Added
- `route` skill: decides for each new request whether it stays in this home or goes to a home below it, from `home-tree.md`. One fit below: the issue goes there. Two fits: one question with the fitting homes. Routing goes down only; a request for a home above or beside gets no issue there (HOME-485).
- `templates/home-tree.md`: the tree of homes, each named by its repo, with Domain, Belongs and Not here (HOME-486). `home-tree.md` is the home's own file.
- OpenSpec change `route-skill`: the design and the evaluation (16 cases).

### Changed
- Orchestrate section 7 step 0 and task step 3 call the `route` skill. `homes.<name>.topics` decide only when a home has no `home-tree.md`; with a tree they are only hints.
- `CLAUDE.md` base block: every new request goes through `route` first; `home-tree.md` in "Where things live".

## [1.1.0] - 2026-11-24

### Added
- `CLAUDE.md` base block, rule 13: a session is resumed only under the account (profile) it was first launched under, never under another.
- OpenSpec change `sticky-session-account` (proposed, not built yet): HOME-484, the terminal helpers keep the first profile recorded for a session and report a session that runs under another one.

## [1.0.1] - 2026-11-22

### Fixed
- `scripts/base-update`: the home is always the folder above the script's `scripts/` folder. The base's own copy, or a test run from inside a home, no longer updates that home.
- A release may turn a base file into a folder, or a base folder into a file.
- Release tags are fetched with `--no-tags`, so they never land among a home's own tags (the sweep's plain fetch did that).

### Changed
- README and `base.manifest`: an update never deletes a home's own file at a base-only path; `scripts/checks/run` reports it, because a home keeps those names free.

## [1.0.0] - 2026-11-22

The first release. Homes made before it have no `VERSION` file; their first `scripts/base-update` finds the base commit they last merged and starts from there.

### Added
- Releases: tags `vX.Y.Z`, this changelog and a GitHub release for each. `main` moves only at a release.
- `VERSION`: the base release a home is on.
- `scripts/base-update`: one command for people and agents. Update to the newest release, to `base.pin`, or to a chosen version; `--dry-run` changes nothing; `--rollback` goes back one release with a new commit; `--check` prints the current, newest and target release. It refuses uncommitted changes and stops with exit 3 when the base cannot be reached.
- Base-owned paths always take the release's exact content. A home's edits to them are saved as a patch in `.local/base-update/` and listed, with where that text belongs; files a home added inside a base folder stay.
- README: "Your own rules and settings", the places a base update never touches.

### Changed
- The `base-update` skill runs `scripts/base-update` instead of its own git steps.
- The sweep reports `base-ahead` when a newer release (or the newest within `base.pin`) is out, and `drift` against the release the home is on.
- `CLAUDE.md` base block: rule 16 names the home section as the place for your own rules (a rule there may replace a base rule it names); "Where things live" lists your own places and `VERSION`.
