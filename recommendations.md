# Recommendations

Habits of work that the base offers but does not force. Each one is marked `[rec: <id>]` where it is written (the `CLAUDE.md` base block, the skills, the worker brief). The mark covers the text after it to the end of its rule, bullet or line, or up to a closing `[/rec]`; that text applies only while its recommendation is on. A hard rule never sits inside a mark.

- On or off: `rec.<id>=on|off` in `.local/config` (this machine) or `home.config` (the home). A key that is not set follows `rec.default`; when `rec.default` is not set either, the recommendation is on. So a home made before recommendations existed keeps working as before.
- A new home: the `configure` skill shows each recommendation below with its line and turns on only the ones the person picks (it writes `rec.default=off` and `rec.<id>=on` for each pick).
- The session-start report names the recommendations that are off. Everything not marked `[rec: ...]` stays a hard rule: the issue record, one session per task, the ask tool, nothing external without a yes, money, production, exact PIDs, secrets, the GitHub account, base-owned paths, global settings.
- A recommendation turned off is simply skipped. Nothing replaces it.

The list. One line each: what it does, then where it is written.

- `short-final`: the final message reports in at most five plain lines (done, waiting for the owner, next) and ends without an offer. `CLAUDE.md` rule 18, orchestrate section 10.
- `tab-names`: next to every session id or tty named to the owner, write the tab title the owner sees. `CLAUDE.md` rule 19, orchestrate section 4.
- `heads-up`: a "Heads up" notice above a session's input box is neither a blocker nor a question; type with it shown and never ask the owner to dismiss it. `CLAUDE.md` rule 10, orchestrate section 3.
- `no-estimates`: no time estimates, dates or deadlines the owner did not ask for. `CLAUDE.md` rule 14.
- `sticky-account`: a session is resumed only under the account (profile) it was first launched under. `CLAUDE.md` rule 13.
- `recheck-owner-action`: after asking the owner for an action only they can do (a sign-in, a click), re-run the check that proves it after 1, 5 and 15 minutes, then ask again. Orchestrate section 3, the worker brief.
- `review-page`: several approvals, or a draft with other choices, go on one review page with an answer per row, saved as given, plus one pointer question. Orchestrate section 8, the worker brief.
- `voice-check`: after a voice interview, an agent with a fresh context reads the whole raw rollout in chunks and checks it against the transcript before any answer is matched. Orchestrate section 9.
- `codex-equal`: Codex runs the owner's tasks the way Claude Code does, with the same rules, skills and hooks. Orchestrate section 9.
- `caffeinate`: on a Mac, keep it awake while this session runs, only with `caffeinate -w <pid of this session>`. Orchestrate section 5.
- `tab-check-models`: a finished-tab verdict of `unsure` goes to one subagent on the `haiku` alias, then once more on the `sonnet` alias; `finished --probe` and `term.sh probe` run in one subagent on the cheapest alias (`haiku`; on Codex its cheapest model). Orchestrate section 6.
- `pr-until-green`: a task that carries its own pull request keeps it until every review comment is answered or fixed and every check passed, then finishes with its link. Orchestrate section 4, the worker brief.
