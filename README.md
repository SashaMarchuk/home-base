# open-home

Turn a plain git folder into an orchestrator "home" for Claude Code and the Codex CLI: every task is a GitHub issue, worker sessions do the work, and decisions go into a log. Plain markdown and bash, no daemon, no database.

[![base-checks](../../actions/workflows/base-checks.yml/badge.svg)](../../actions/workflows/base-checks.yml) · [Latest release](../../releases/latest) · [Changelog](CHANGELOG.md) · [MIT licence](LICENSE)

> [!NOTE]
> Formerly `home-base`. The repo was renamed to `open-home` on 2026-12-12 (release 1.16.0). Old links, clones and `git fetch` on the old URL redirect here, so nothing breaks. To use the new name in a home: `git remote set-url base <the open-home URL>`, and the same URL as `base.url` in `home.config`.

```mermaid
flowchart LR
  P["personal home"] -->|routes a request| W["work home"]
  P -->|routes a request| C["club home"]
  W --> I["GitHub issue"]
  I -->|claim| S["worker session"]
  S -->|finish: one final comment| I
  I -->|a question| You(("you"))
```

## Quickstart

1. `git clone <this repo's URL> ~/homes/personal-home && cd ~/homes/personal-home`
2. Start `claude` or `codex` there and say `configure`. It asks a few plain questions and sets up your home.
3. Say `status`. Then ask for anything: each request becomes an issue in the home that owns it.

| | Claude Code | Codex CLI |
|---|---|---|
| Start | `claude` in the home folder | `codex` in the home folder; trust the folder, then type `/hooks` once |
| Rules it reads | `CLAUDE.md` | `AGENTS.md` (a link to `CLAUDE.md`) |
| Skills | `.claude/skills/` | `.agents/skills/` (the same folder) |
| Hooks | `.claude/settings.json` (written by `configure`) | `.codex/hooks.json` |

> [!WARNING]
> Clone the repo; do not use "Use this template". A template copy cuts the shared history, and base updates stop merging. Never commit secrets, personal values or raw data to a home (see [What never goes into a home](#what-never-goes-into-a-home)).

## Words used here

- **home**: one git repo for one area of your work, opened by an agent as that area's orchestrator.
- **base**: this repo. Homes take its releases with `scripts/base-update`; your own files stay yours.
- **orchestrator**: the session opened in a home. It takes requests, opens issues and starts workers.
- **worker**: a session that does one task (one issue) and reports back.
- **claim**: a worker marks an issue as its own (`scripts/home-log start`), so no two sessions take one task.
- **finish**: the worker's one final comment on the issue, then the issue closes.
- **park**: stop a session at a question; the question and a resume line go to its issue.
- **freeze / thaw**: close a group of sessions with a snapshot, and reopen them later.
- **unit**: an optional part of a home's domain, one folder with a one-line `UNIT.md`.
- **decision**: an owner's choice, quoted word for word in the append-only `DECISIONS.md`.

## What a home gives you

- **One task, one issue**, in the home that owns the work. `scripts/home-log` writes the record: one comment per session run, claimed with a label, finished with one final comment. The GitHub app on a phone is enough to see what runs and to answer questions.
- **Git holds knowledge, not state:** rules (`CLAUDE.md`; `AGENTS.md` is a symlink to it for Codex), skills, small bash scripts, a markdown wiki and an append-only `DECISIONS.md`. No database, no daemon, no state file.
- **Homes work together:** a request that belongs to another home gets its one issue there; a parent home shows its children's issues, questions and sessions in one status.
- **Safe by default:** hooks block killing processes by pattern, force-pushing main, switching CLI accounts and writing personal values (cards, phone numbers, IBANs, document numbers, tokens) into tracked files. The same checks run as a git pre-commit hook and in CI.

## What you need

- macOS or Linux with `bash`, `git`, `jq`, `python3` and `perl`.
- The GitHub CLI, logged in: `gh auth login` (`gh api user` prints your login).
- Claude Code (`claude`) or the Codex CLI (`codex`), or both: a home works with either from the same files.
- Optional, macOS only: iTerm2, for the terminal helpers that open and close worker tabs for you. Without it you get the worker prompts to paste yourself.

## Two kinds of home

Start with one. Most people end up with a personal home plus one domain home per company, client or project.

### A. A personal home

The orchestrator over everything you do: it routes each request to the home that owns it and shows one status across all of them.

1. Clone this repo (do not use "Use this template": it cuts the shared history, and base updates stop merging):
   ```
   git clone <this repo's URL> ~/homes/personal-home && cd ~/homes/personal-home
   ```
2. Start your agent there (`claude` or `codex`; in Codex, trust the folder and, after the first start, type `/hooks` once to trust the home's hooks) and say `configure`. It asks a few plain questions: who owns the home, what it is for ("everything I do; routes work to my other homes"), what must never enter it, your own rules, the repository name, the file language, a team board. Everything else gets a default you can change later by telling the agent.
3. It writes `home.config`, `.local/config`, the home section of `CLAUDE.md`, the hooks settings and a starting wiki, removes the base-only files, renames `origin` to `base` (push disabled) and points `origin` at your new private repo. Whatever it could not do itself (create the repo, push, add the labels) it lists as lines to run.
4. Say `status`.

Unattended instead: fill a copy of `templates/answers.example` and run `scripts/configure --answers <file> --labels`.

### B. A domain home

The home of one company, client or project, for example `work-home` for your job or `client-home` for one client. Same steps as A in a new folder; answer the purpose with that domain ("everything for Acme: tickets, releases, reviews") and the boundary with what must stay out ("nothing from other clients, nothing personal"). A session opened there only ever sees that domain.

## Wire homes together

Each home names the homes it works with in its own `home.config`, one block per home, then commits it:

```
homes.<name>.repo=<owner>/<repo>          its GitHub repo
homes.<name>.path=~/homes/<folder>        its local clone on this machine (for status and to start its orchestrator)
homes.<name>.role=child                   parent | child | peer
homes.<name>.topics=word,word,two words   requests about these go to that home
```

- **parent / child:** the parent routes work down and shows the child's issues, questions and sessions in its status (`scripts/home-status --all`). The child owns its queue and closes its own issues.
- **peer:** a home of equal rank; a hand-off to it carries a brief and links only, never the other domain's details.
- **topics:** the fallback for a home without `home-tree.md` (below); only the routing home reads them. A request that fits one home goes there; fits none, stays here; fits two, you get one question. They are committed in the routing home's `home.config`, so use generic words ("sprint", "release", "newsletter"), never client, company or people names: `scripts/checks/run` blocks a term of the routing home's boundary list (`guard.boundary_terms`) there like in any other committed file.
- **`home-tree.md`:** the tree of all your homes, the same copy in every home, at the home's root (start from `templates/home-tree.md`). It draws the tree like the `tree` command, each home named by its repo, then gives each home three lines: Domain, Belongs, Not here. The `route` skill reads it for every new request: the request stays in this home, goes to the one home below it that fits, or becomes one question when two fit. Routing goes down only: a child never hands a request to its parent or to a sibling; it says which home owns it. A home's copy needs the full lines only for itself and the homes below it, so it passes its own boundary check.

Tell the agent ("add my work home as a child: repo you/work-home, folder ~/homes/work-home, topics standup, sprint, acme"), or put the lines in the answers file before `configure`.

### Example: three homes

<details>
<summary>Show the example</summary>

`personal-home` is the parent of `work-home` (a job) and `club-home` (a volunteer club). In `personal-home/home.config`:

```
homes.work.repo=you/work-home
homes.work.path=~/homes/work-home
homes.work.role=child
homes.work.topics=acme,sprint,standup,release,on-call
homes.club.repo=you/club-home
homes.club.path=~/homes/club-home
homes.club.role=child
homes.club.topics=club,members,newsletter,events
```

In `work-home/home.config` and `club-home/home.config`, each names the parent only:

```
homes.personal.repo=you/personal-home
homes.personal.path=~/homes/personal-home
homes.personal.role=parent
```

Now, in the personal home, "prepare the release notes for Acme" opens one issue in `work-home` (none in `personal-home`) and starts the work home's orchestrator; "draft the club newsletter" goes to `club-home`; "renew my passport" stays in `personal-home`. `status` in the personal home lists all three homes' issues, your open questions and the running sessions. A task you start directly in `work-home` shows up there too. Each home can use its own GitHub login: set `gh.config_dir=<dir>` in that home's `.local/config`. `home-status` reads a related home from its own folder with that home's `gh.config_dir`, never with the calling home's; an account picked per folder by your shell's startup file does not reach it, so set `gh.config_dir` there.

</details>

## Take base updates

The base ships releases: git tags `vX.Y.Z` ([SemVer](https://semver.org): a major release asks you to do something by hand and says what in its notes), each with a section in `CHANGELOG.md` and a GitHub release. `main` is always the newest release. `VERSION` in your home says which release it is on. Nothing updates by itself: you choose when.

```
scripts/base-update --check            # this home's release, the newest one, the target
scripts/base-update --dry-run          # what an update would change; changes no file or commit
scripts/base-update                    # update to the newest release (or to base.pin)
scripts/base-update 1.4.0              # move to that release (an older one too)
scripts/base-update --rollback         # back to the release before the last update
```

- It refuses to run with uncommitted changes to tracked files, and stops with exit 3 and changes nothing when the base cannot be reached.
- It makes one commit and never pushes: look at it, run `scripts/checks/run`, then `git push`.
- It sets every path the base owns (`base.manifest`) to the release's exact content: the base folders and files, and the base block of `CLAUDE.md` (your home section below the `BUFFER` lines stays as it is). It never touches anything else, and the base-only paths (its README, openspec) never enter your home. It never deletes a file of yours at such a path either; `scripts/checks/run` reports it, because a home keeps those names free.
- `--check` and `--dry-run` change no file and no commit; they only fetch the release tags into `refs/base-tags/`.
- **Pin a version:** put `base.pin=1.4` in `home.config` (or `.local/config` for one machine only). Updates then stay on the newest `1.4.x`; `base.pin=1.4.2` holds exactly that release. Remove the line to follow the newest release again.
- **Roll back:** `scripts/base-update --rollback` makes a new commit with the previous release's content. It never resets or force-pushes, so it is safe after a push and in a home that several people share. One step only; run an update to move forward again.
- **First update of a home made before releases** (no `VERSION` file): the command finds the base commit your home last merged and starts from there. If your home has no copy of the command yet, run it once from the release itself:
  ```
  git fetch --no-tags base '+refs/tags/v*:refs/base-tags/v*'
  bash <(git show refs/base-tags/v1.0.0:scripts/base-update) 1.0.0
  ```
- In an agent session, say `update from base` (the `base-update` skill runs the same command). A session start prints `SWEEP base-ahead ... base release vX.Y.Z is out` when there is one to take.

## Your own rules and settings

A base update never touches these, so put everything of yours here rather than in a base file:

| Yours | Where |
|---|---|
| Rules for the agent, standing approvals | the home section of `CLAUDE.md`, below the four `BUFFER` lines. A rule there may replace a base rule it names. |
| Settings shared by everyone who uses the home | `home.config` |
| Settings of one machine, secrets paths | `.local/config` (gitignored) |
| Your own scripts | `tools/` |
| Your own skills | `.claude/skills/<a name the base does not use>/` |
| Knowledge and decisions | `wiki/`, `DECISIONS.md` |

If you edited a base-owned file anyway, an update keeps your edit: it merges it into the release (three-way: the release you were on, the new one, your file). A clean merge is committed with the release. On a conflict (the release changed the same lines) the commit holds the release's file, and your working tree holds the merge with conflict markers (`<<<<<<< release vB`, `||||||| base vA`, `>>>>>>> this home`); the command exits 4 and lists the files. Resolve each and commit it, or take the release with `git checkout HEAD -- <file>`; the `base-update` skill does this for you and asks you only when the two changes contradict or the file is a guard or a hard rule. An edit to code (anything under `scripts/`, `.githooks/` or `.github/`, `.codex/hooks.json`, the hook and plugin templates `templates/settings.json` and `templates/codex-config.toml`, any executable file) is never kept on its own: the commit and the working tree keep the release's file, and the merge (clean, or with markers) waits for your review in `.local/base-update/review-<release>/`, not executable, so it cannot run before you look (listed under `HELD`); edits to text (skills, templates, the base block) are kept, and the update commit runs no commit hook. `scripts/checks/run` fails while a marker is left. A copy of every edit is also saved in `.local/base-update/<from>-to-<to>-<time>.patch`. An edit the release cannot take (it removes the file, a binary file or a link) is listed and kept only in that copy. Files you added inside a base folder (for example `scripts/my-tool`) stay where they are and are listed; `tools/` is the better place. A fix the base itself needs goes to the base as an issue or a pull request.

This merge runs from the release you update from onwards: a home still on a release before 1.6.0 takes the update with its old command, which saves the edits as a patch instead. To merge on that first update, run the new command once from the release itself: `git fetch base 'refs/tags/v1.6.0:refs/base-tags/v1.6.0' && bash <(git show refs/base-tags/v1.6.0:scripts/base-update) 1.6.0`.

## Units (optional)

A home can split its work into units: parts of its domain, one folder each. It is off until `home.config` holds `units.dir=units`; without that line nothing changes.

- `scripts/unit new <slug>` makes `units/<slug>/` with `UNIT.md`. Write one sentence there: what the unit is and what belongs to it. `--from <folder>` copies a folder of your own as the start (your template: notes, checklists, anything).
- `scripts/unit list` prints each unit with its sentence. The `route` skill reads these lines to pick the unit of a request; two fits are one question.
- `scripts/home-log new --unit <slug>` gives the task the label `unit:<slug>` (made in the repo when missing).
- `scripts/home-status --by-unit` groups the open issues by unit.

The base reads only `UNIT.md`, and only its sentence. What else a unit holds, and how you keep it, is yours.

## TODOs for later

Say "add a TODO …" (or the phrase your home section names) and the `todo` skill saves it at once: an issue with the label `todo` and, when you gave a date, the first body line `Due: YYYY-MM-DD`. The reply is the link; any question comes after the save, and an unanswered one loses nothing.

- `scripts/home-log new --label todo --due 2026-12-20 ...` is the same from a script.
- `scripts/home-due` lists the TODOs whose date has come; `--apply` moves them to `status:ready`. Session start shows the list; the orchestrator's queue step and the daily `home-sweep` workflow run `--apply`.
- Anything that can open an issue (a chat assistant with GitHub access, the GitHub app) can capture: the label `todo` and the `Due:` line are the whole contract. `home-due` also reports a `todo` issue that came without a status label or with a date it cannot read.

## Recommendations

Some rules of the base are habits of work, not safety rules: the length of the final message, tab titles next to session ids, re-checking an action the owner was asked to do, review pages for approvals and others. They are recommendations: `recommendations.md` lists them, and each is marked `[rec: <id>]` where it is written. Turn one off or on with `rec.<id>=off` or `rec.<id>=on` in `home.config` (or `.local/config` for one machine); a key that is not set follows `rec.default`, and with that unset too, the recommendation is on, so a home made before 1.6.0 works as before. A new home made with `configure` is asked which ones it wants and turns on only those (`rec.default=off`). The session-start report names the ones that are off.

## What never goes into a home

Git holds links and knowledge only. Never commit secrets or tokens, personal values (phone, passport or tax numbers, cards, IBANs), call recordings or raw transcripts, or data copied from another home or client. The checks block the patterns they know; the rest is on you. `.local/` (machine settings, registry, scratch) is gitignored. A voice-interview transcript (`scripts/voice-collect`) goes to a path outside git.

## Troubleshooting

<details>
<summary>Show the fixes</summary>

- **`gh` uses the wrong account:** set `gh.config_dir` in that home's `.local/config`; every script exports it as `GH_CONFIG_DIR`. Never switch accounts.
- **Status labels are missing:** run `scripts/labels` in the home (`gh auth refresh -s repo` first if it says the login may not manage labels).
- **`home-log` exits 4:** the text looked like a personal value or another domain's term; change the wording.
- **Codex ignores the rules or hooks:** trust the folder, then `/hooks` once.
- **No tabs open:** the terminal helpers are on only on macOS with iTerm2: `scripts/configure --set terminal_helpers=on`.
- **Status says `sessions: unknown`:** add `homes.<name>.path` for that home on this machine.
- **Status says `issues: cannot read <repo>`:** the login of that home (`gh.config_dir` in its `.local/config`) cannot read the repo.

</details>

## What is where

<details>
<summary>Show the map, the terminal helpers and the tests</summary>

| Path | What |
|---|---|
| `CLAUDE.md` | base block (rules, where things live), a fixed four-line buffer, then your home section |
| `.claude/skills/` | `orchestrate`, `task`, `status`, `wiki`, `decide`, `configure`, `dreams`, `base-update` (`.agents/skills` is the same folder, for Codex) |
| `scripts/` | `home-log`, `home-sweep`, `home-due`, `home-status`, `labels`, `limits`, `configure`, `base-update`, `unit`, `voice-collect`, `checks/run`, `hooks/`, `term/term.sh`, `tests/` |
| `.codex/` | `hooks.json`: the same hooks for Codex (the home's own `config.toml` sits beside it) |
| `templates/` | the files `configure` writes into a home |
| `base.manifest` | which paths the base owns and which stay in the base only |
| `VERSION` | the base release a home is on |
| `CHANGELOG.md` | what each release changed (base only) |
| `openspec/` | the base's requirements (base only) |

The terminal helpers (`scripts/term/term.sh`) open, freeze and thaw Claude Code tabs only. `survey`, `state`, `send`, `park`, `resume` and `close` also run from a Codex session, and park, resume and close of a Codex tab (once its SessionStart hook has recorded its thread id) are built and tested on a fake terminal only, not yet checked on a real Codex tab. `term.sh finished` lists, without touching anything, which tabs `close` would accept. After a reboot or a crash, `term.sh reconcile` marks a registry entry lost (never closed) when its session runs nowhere it was recorded: its process is gone and its tab is gone or no longer runs it (a window iTerm2 restores with the same tab ids and fresh shells counts as gone). `term.sh reopen --lost` reopens lost entries in their group windows with their resume lines (sessions already running, and entries whose issue is closed, finished, released or taken over by another run, are skipped), `term.sh forget <session id>` closes a lost entry that must not come back, `term.sh adopt <tty>|--all` records tabs this home did not open (typing nothing; they stay the owner's tabs), and `term.sh regroup --dry-run` prints which registered tabs sit outside their group's window: the iTerm2 AppleScript backend cannot move a tab, so regroup moves nothing. These five are tested on a fake terminal only. A session is found by its process name: the kill guard sees only a process named exactly `claude` or `codex`, and the helpers one named as `launch.command` (default `claude`) or `codex`; a wrapper under another name is not seen. The hooks and the session-end stub support Claude Code and Codex; Codex runs them once you trust the folder and, with `/hooks`, the home's hooks. Known limit: a Claude Code session started from a Codex shell inherits `CODEX_THREAD_ID`, so `home-log` records it as a Codex run and `term.sh open`, `freeze` and `thaw` refuse to run in it.

Run `scripts/tests/run.sh` to test the scripts (needs bash, jq, perl, python3, git; no network; a full run takes a few minutes).

</details>

## Changing the base and making a release (base maintainers)

<details>
<summary>Show the release steps</summary>

1. Each change (one branch, one pull request) adds its own note `release/notes/<branch>.md` (format in `release/notes/README.md`: a `bump:` line, then Keep a Changelog sections) and never edits `VERSION` or `CHANGELOG.md`. Parallel changes then never conflict on those two files.
2. Right before a change merges, its branch runs `release/assemble` as its last commit (several changes released together: merge them into one release branch first, then assemble there). It writes the next version into `VERSION` (the largest bump among the notes), adds one `## [X.Y.Z] - <date>` section to `CHANGELOG.md` and deletes the notes. Commit it as `Release X.Y.Z: <one line>`.
3. After the merge into `main`, tag the merge commit (`git tag -a vX.Y.Z -m vX.Y.Z <commit>`), push the tag, then make the GitHub release from that changelog section: `gh release create vX.Y.Z --verify-tag --title vX.Y.Z --notes-file <section>`.

`main` moves only at a release, so a fresh clone is always a release. A change still open keeps only its note, so the next change to merge never conflicts with it on `VERSION` or `CHANGELOG.md`.

</details>

Licence: MIT (see LICENSE)
