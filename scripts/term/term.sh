#!/usr/bin/env bash
# term.sh: open, read, type into and close terminal tabs (iTerm2) for this home.
#
#   term.sh open <dir> [--issue N] [--role worker|orchestrator] [--group G] [--name TEXT] [--tmux] [--brief TEXT | --brief-file F]
#                                    (placed in its group's window when term.groups is set or --group is given, in
#                                    the window term.role.<role>.window names when that is set; started with
#                                    --name: TEXT, else the default name, see "Session names" in sessions.sh;
#                                    --tmux: in a new detached tmux session "<home folder>-<issue>", no window)
#                                    -> prints "<session_id> <tty> <pid>"
#   term.sh screen <target> [--lines N]
#   term.sh state  <target>          -> gone | dialog | busy | bg | text | idle | shell; exit 3 on text
#                                       (text in the box, unproven: a suggestion or a draft; state types nothing to
#                                       tell them apart, so it never says "draft"; only probe does)
#   term.sh probe  <target>          -> box=empty | suggestion | draft | unsure (rule 19); exit 0 on empty and suggestion, else 3;
#                                       a tab it may not probe also prints box=unsure
#   term.sh send   <target> <text> [--after "<check command>"] [--timeout S]
#   term.sh send   <target> --relay "<the owner's own words>"
#   term.sh send   <target> --cancel-dialog
#   term.sh park   <target> [--issue N] [--adopt] [--timeout S]
#   term.sh resume <session_id> [--message TEXT | --silent]
#   term.sh close  <target> [--issue N] [--adopt] [--repo OWNER/REPO] [--timeout S] [--stop-tasks]
#                                    (Claude Code's "Background work is running" dialog at /exit: "Exit and stop
#                                    tasks" only with --stop-tasks or when every item matches term.close.pass_work,
#                                    else "Stay" and exit 3; "Move to background" is never picked)
#   term.sh finished [--json] [--probe] -> "<tty> <session_id> <issue|-> <verdict>" per open tab of the registry;
#                                       verdict: closable | keep:<reason> | unsure:<what could not be read>,
#                                       from the checks of close; read only (no key, no write, nothing closed);
#                                       --probe: a tab whose only doubt is text in its box (unsure:box) gets the box
#                                       probe (one x, rule 19): empty or suggestion -> closable, a draft -> keep:draft
#   term.sh autoclose <session_id> --tty T --pid P [--read-at S]
#                                    -> one shot, started detached by scripts/hooks/close-signal after the owner's read
#                                       answer; never by hand, refused inside a session; it runs close itself
#   term.sh survey [--cwd DIR]       -> "<tty> <pid|-> <claude|codex|shell> <session_id|-> <cwd>" per live tab; the id
#                                       is the registry's only while its entry names that tab and that process, else -;
#                                       codex only for a Codex tab whose registry entry names its one codex process
#   term.sh freeze ... --hard         -> see scripts/term/freeze.sh
#   term.sh thaw [<id>|latest] ...    -> see scripts/term/thaw.sh
#   term.sh reconcile [--dry-run]    -> "LOST <session_id> <tty>" per open entry whose tab AND process are gone;
#                                       it is marked lost (not closed) so reopen finds it; see scripts/term/recover.sh
#   term.sh adopt <tty>... [--issue N] [--repo R] [--group G] | adopt --all
#                                    -> records live tabs this home did not open (adopted, typing nothing)
#   term.sh reopen [--lost | <session_id>...] [--dry-run] [--message TEXT]
#                                    -> reopens lost sessions after a reboot, one window per group
#   term.sh forget <session_id> [--reason TEXT]
#                                    -> closes a lost entry that must not be reopened (types nothing)
#   term.sh regroup [--all] [--dry-run]
#                                    -> moves registered tabs (--all: every live claude or codex tab, placed by its
#                                       place tag, else its folder's group) into their group's window, and out of
#                                       a window that also holds live sessions of another group or place ("-> new");
#                                       prints MOVE, then MOVED or SKIP <tty>: <state> per tab (a pane of a split tab
#                                       moves alone; into a window whose layout is a grid it joins a grid tab with room,
#                                       see "Layout" in sessions.sh); a tab that is busy,
#                                       runs background work or holds text is never moved (exit 1 when one was
#                                       skipped). Moving needs the mover: term.iterm_python in .local/config names a
#                                       Python with the iterm2 module and iTerm2's Python API is on (iterm-move.py);
#                                       without it nothing moves (exit 3). A real run also tags this home's tabs.
#   term.sh names [--dry-run]        -> checks and fixes the names of this home's live tabs (the session's name) and of
#                                       each window that holds tabs of one place only (its place's name); prints
#                                       "WINDOW|TAB <tty> same|named|split <name>"; --dry-run: "NAME" lines only.
#                                       Each launch (open, resume, reopen, thaw) and regroup does the same for its tabs:
#                                       see "Window and tab names" in sessions.sh. Exit 3 without the namer.
#   term.sh survey --json            -> one JSON object per live tab: tty, window, tab, pid, kind (claude,
#                                       codex or shell), session_id and where it came from, profile, status,
#                                       cwd, registered, issue, role, resume line (null = resume: manual), caller,
#                                       title (the tab title the owner sees, without the status glyph and
#                                       " (claude)"; for display next to an id only, never a target)
#
# A tab counts as a session when a claude process runs on it. A Codex tab (a codex process) has a
# thread id only while its record matches the live tab (see sessions.sh); then park, resume and
# close work on it (park and close with --adopt: open never starts a Codex tab), and a tab without
# one is listed only. Its screen is read with the same readers: Codex's box is its last "›" line and the
# indented lines under it, and its lower-case key hints ("enter confirm · esc skip") mark a dialog; no
# input box found means refused, nothing typed. open, freeze and thaw launch or reopen Claude Code
# tabs only: in a Codex session (CODEX_THREAD_ID set) or with launch.command=codex they exit 3.
#
# A tmux pane is a tab too (tab id "tmux:<pane id>", window "tmux:<session id>"): every verb reaches it by its tty,
# and every tmux call names the pane by its id after checking that the pane still sits on that tty.
#
# <target> is a tty (ttys003 or /dev/ttys003) or a session id from .local/registry.json.
# A tab title is never accepted: titles drift.
#
# --adopt (close and park): the owner's own tab, opened by hand and not in the registry. Use it
# only when the owner named this tab or asked to close it. A tab recorded this way stays the owner's:
# close needs --adopt on it every time, and finished keeps it (keep:owner-tab). The target must be a tty; exactly one
# claude process must run on it (its exact PID, command line checked) and its screen must read.
# Every other check stays. Close with --adopt checks the issue when one is given and needs none
# otherwise; park with --adopt needs the session's id (from its command line, --session-id or --resume,
# or from its session file, see sessions.sh) and a resume line, and a home-log comment of that session's run on the issue (run
# 'scripts/home-log start <n> --run-id <session id>' first). The tab is recorded in the registry
# with "adopted": true and no issue before the first keystroke (a ghost probe
# or the exit command); the issue is added only after the park checkpoint or the close's
# finished-issue check succeeded, so a failed call leaves the tab bound to no issue.
#
# Rules this file enforces (see openspec/specs/terminal-helpers in the base):
#  0 a new tab is created with its launch line as the tab's command (the login shell runs it and stays
#    as a shell afterwards); nothing is typed into a new tab, and the focus is given back at once
#  1 tabs are addressed by tty and verified against the recorded tab id and pid
#  2 every file it writes is under <home>/.local/
#  3 send waits for no dialog, no running turn and an empty input box
#  4 a "Heads up" notice ("0: Dismiss") above the box is not a blocker: it is never dismissed, state reads
#    the screen under it, and send, park, close and freeze type into the empty box with it shown. Its digit
#    keys act only on an empty box, so a text that starts with a digit gets a leading space first
#  5 the box probe (rule 19) runs before send types, and before close, park and freeze end a session
#  6 after Enter the screen is re-read; a swallowed Enter is pressed once more, never twice
#  7 a dialog is answered only by send --after: once the check passes, the screen is read again,
#    and only a login dialog (term.login_dialog_re) that still has a free-text row is answered there.
#    The check must prove the login, e.g. a CLI identity call: an empty check, true, :, exit 0,
#    echo ... and test 1 are refused
#  8 close only on a finished session: the issue has a final home-log comment of this session's own run
#    (the id it started with; any run's for the owner's own tab and for an orchestrator tab) and no owner label
#    (checked on GitHub), no dialog, no running turn, no background work, a box the probe proves empty;
#    it types /exit (and answers only the background-work dialog that /exit opens, by its labelled row: HOME-545),
#    verifies the PID is gone, exits the shell, and prints "CLOSED <id> <tty> box=<what it held>". A PID that lingers is reported, never killed.
#    "exit" is typed only into a lone shell (one zsh, bash, ksh or sh beside login on the tty); when the
#    session was gone before close ran, also only at an empty prompt, else close refuses. A tab whose
#    launch is not over (no process recorded) is refused
#  9 park writes the open question and the resume command to the issue, then exits; it refuses
#    when a real unsent draft exists or a turn is running (a running turn is never interrupted)
# 10 resume reopens the recorded session id with one message: --message TEXT replaces the default,
#    --silent sends none; the default asks it to re-ask its open question only when the run's
#    home-log comment on the issue holds "Open question for the owner", else to continue
# 11 open refuses under memory pressure, when memory cannot be read, or at the worker cap
# 12 a PID is signalled only by exact number, after its command line was checked
# 13 no function name starts with an underscore
# 14 the launch command, profile and model come from .local/config only; the model is an alias
# 15 --adopt takes only a tty with exactly one claude process on it and records the tab before acting;
#    the recorded issue is set only after the park or close check on that issue succeeded
# 16 send --relay types the owner's own words into the free-text row of the dialog open on that tab
#    (picked by its number, as the login poke does), checks they show on screen, then presses Enter;
#    it refuses when no dialog or no free-text row is open and never picks a listed option; a checkbox
#    dialog (rows "N. [ ] label") is refused too: only the owner answers it, in that tab
# 17 send --cancel-dialog presses Esc once on a dialog open on that tab (when the owner says to
#    dismiss it) and checks that the dialog closed
# 19 the box probe: one "x" is typed into the box and the box is read back. Only "x" back: the box was empty
#    or showed a suggestion or placeholder (the first key hides it): one backspace, then the box must be empty
#    again (or show that same suggestion). The text plus one "x": an unsent draft: one backspace, the draft must
#    read back unchanged, and the call refuses (exit 3) printing "draft: <text>". The marker not seen, or any
#    other change: nothing more is typed and the call refuses (box=unsure). No probe on a dialog, a running turn,
#    vim normal mode or a screen with no box. Codex draws no busy marker while a turn streams: on a Codex tab
#    its rollout log decides (the last of task_started, task_complete, turn_aborted), and a log that cannot be
#    read refuses. park with a dialog open cancels it, then probes the box under it (box=dialog+<result>). Every probe adds a line (verb, tty, session, box, text) to
#    .local/box-log.jsonl; a draft's text is also saved in .local/drafts/<time>-<tty>.txt (never git, never the
#    issue). close and park print box=<empty|suggestion|none|dialog> and record it in the registry; park also
#    writes "Input box: <what it held>" in its checkpoint. term.close_with_draft has one value, refuse (default):
#    no path closes, parks or freezes a tab with a draft. Never end a session tab another way (kill, closing
#    the window): only these verbs read the box first
# 18 close and park refuse the session that runs the call; after the session's process is gone they TERM its own
#    helpers that still run (processes below it matching term.helpers_re, and their children), each by exact PID
#    and only while its command line is the one listed before the exit
#
# Config (.local/config overrides home.config):
#   terminal_helpers=on            required for every verb
#   term.max_workers=4             open worker tabs allowed at once
#   term.min_free_pct=20           refuse to open below this free-memory percentage (0 = no check)
#   term.login_dialog_re           extended regex (case-insensitive) a dialog must match to be
#                                  answered by send --after (default: log in, sign in, session expired...)
#   labels.needs_owner             label of an issue waiting on the owner (default needs-owner)
#   term.close_with_draft=refuse   a draft in the box always refuses close, park and freeze (the only value)
#   term.names=on                  off: no window or tab title is ever set
#   term.group.<g>.title           the name of group <g>'s window; term.name_window, term.name_model: see sessions.sh
#   term.helpers_re                extended regex (case-insensitive) of a session's helpers stopped after close
#                                  and park (default playwright|mcp|modelcontextprotocol; empty: none)
# Launch keys, read from .local/config only (never home.config):
#   launch.command=claude          the command that starts a session (one word)
#   launch.profile_flag=           flag put before the profile value; empty = no profile is passed
#   launch.profile.orchestrator / launch.profile.worker   the profile value per role
#   launch.model                   passed as "--model <alias>" when set
#   term.sessions_dirs             where Claude Code writes <pid>.json per live session (see sessions.sh)
# close reads the issue with gh (repo: --repo, else repo in home.config).
# Test seams: TERM_SH_BACKEND=fake (sources ../tests/stubs/term-fake), TERM_SH_POLL,
#   TERM_SH_SETTLE, TERM_SH_OPEN_WAIT, TERM_SH_EXIT_WAIT, TERM_SH_LOCK_TIMEOUT, TERM_SH_HOME_LOG.
# Exit: 0 ok, 2 usage, 3 refused by a rule, 4 tab or session not found, 5 timed out.
#
# bash 3.2 compatible. Needs jq, gh and perl; the real backend needs osascript, ps, lsof, memory_pressure (tmux for panes).

set -u
TERM_SH_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
. "$TERM_SH_DIR/../lib/config"

LOCAL_DIR="$HOME_ROOT/.local"
REG="$LOCAL_DIR/registry.json"
LOCK="$LOCAL_DIR/registry.lock"
POLL=${TERM_SH_POLL:-2}
SETTLE=${TERM_SH_SETTLE:-1}
OPEN_WAIT=${TERM_SH_OPEN_WAIT:-30}
EXIT_WAIT=${TERM_SH_EXIT_WAIT:-30}
LOCK_TIMEOUT=${TERM_SH_LOCK_TIMEOUT:-20}
HOME_LOG=${TERM_SH_HOME_LOG:-$TERM_SH_DIR/../home-log}
CHUNK=200   # longer single writes are dropped silently by the terminal

RULE=$'\xe2\x94\x80'    # box border character
PROMPT=$'\xe2\x9d\xaf'  # input prompt character
CODEX_PROMPT=$'\xe2\x80\xba'  # Codex's input prompt character
UPARROW=$'\xe2\x86\x91'      # "↑ N more": the top rule of a draft taller than its box
NBSP=$'\xc2\xa0'
LOCK_HELD=0

die() { local c=$1; shift; echo "term.sh: $*" >&2; exit "$c"; }
note() { echo "term.sh: $*" >&2; }

# ------------------------------------------------------------------ real backend
# Every outside effect goes through a be_* function so tests can swap them.

osa_session() { # osa_session <screen|type|cr|esc|bs> <tty> <tab id or ""> [text]
  osascript - "$1" "/dev/$2" "$3" "${4:-}" <<'OSA'
on run argv
  set act to item 1 of argv
  set tt to item 2 of argv
  set tabid to item 3 of argv
  set txt to item 4 of argv
  tell application "iTerm2"
    repeat with w in windows
      repeat with t in tabs of w
        repeat with s in sessions of t
          if (tty of s) is tt and (tabid is "" or (id of s) is tabid) then
            if act is "screen" then return (contents of s) as text
            if act is "type" then tell s to write text txt newline NO
            if act is "cr" then tell s to write text (character id 13) newline NO
            if act is "esc" then tell s to write text (character id 27) newline NO
            if act is "bs" then tell s to write text (character id 127) newline NO
            return "TERM-SH-OK"
          end if
        end repeat
      end repeat
    end repeat
  end tell
  return "TERM-SH-NOTFOUND"
end run
OSA
}

iterm_running() { [ "$(osascript -e 'application "iTerm2" is running' 2>/dev/null)" = "true" ]; }

# A tmux pane is a tab too: its tab id is "tmux:<pane id>" (as %12) and its window "tmux:<session id>" (as $3).
# Every tmux call names the pane by its id and first checks that the pane still sits on the recorded tty.
tmux_pane() { case "$1" in tmux:%[0-9]*) printf '%s\n' "${1#tmux:}" ;; *) return 1 ;; esac; }
tmux_on() { # tmux_on <tty> <pane id>: the pane exists and runs on that tty
  [ "$(tmux display-message -p -t "$2" '#{pane_tty}' 2>/dev/null)" = "/dev/$1" ]
}
tmux_tabs() { # -> "tmux:<pane id> <tty> tmux:<session id>" per pane of the tmux server; nothing when no server runs
  command -v tmux >/dev/null 2>&1 || return 0
  tmux list-panes -a -F 'tmux:#{pane_id} #{pane_tty} tmux:#{session_id}' 2>/dev/null | sed 's# /dev/# #'
  return 0
}
tmux_env() { # -> "env -i NAME='value' ..." with the login basics only, as a new terminal tab starts
  local out="env -i TERM=xterm-256color"
  [ -n "${HOME:-}" ] && out="$out HOME=$(shq "$HOME")"
  [ -n "${USER:-}" ] && out="$out USER=$(shq "$USER")"
  [ -n "${LOGNAME:-}" ] && out="$out LOGNAME=$(shq "$LOGNAME")"
  [ -n "${SHELL:-}" ] && out="$out SHELL=$(shq "$SHELL")"
  [ -n "${LANG:-}" ] && out="$out LANG=$(shq "$LANG")"
  [ -n "${TMPDIR:-}" ] && out="$out TMPDIR=$(shq "$TMPDIR")"
  [ -n "${SSH_AUTH_SOCK:-}" ] && out="$out SSH_AUTH_SOCK=$(shq "$SSH_AUTH_SOCK")"
  printf '%s\n' "$out"
}
tmux_key() { case "$1" in cr) echo Enter ;; esc) echo Escape ;; bs) echo BSpace ;; *) return 1 ;; esac; }

be_screen() { # be_screen <tty> <tab> -> screen text; rc 4 when the tab is gone
  local out p
  if p=$(tmux_pane "$2"); then
    tmux_on "$1" "$p" || return 4
    tmux capture-pane -p -t "$p" 2>/dev/null || return 4
    return 0
  fi
  # iTerm2's AppleScript fails now and then while it redraws ("Invalid index"): one more read before "gone"
  out=$(osa_session screen "$1" "$2" 2>/dev/null) || { sleep 0.5; out=$(osa_session screen "$1" "$2"); } || return 4
  [ "$out" = "TERM-SH-NOTFOUND" ] && return 4
  printf '%s\n' "$out"
}
be_type() { # be_type <tty> <tab> <text>
  local p
  if p=$(tmux_pane "$2"); then tmux_on "$1" "$p" && tmux send-keys -t "$p" -l -- "$3" 2>/dev/null || return 4; return 0; fi
  [ "$(osa_session type "$1" "$2" "$3")" = "TERM-SH-OK" ] || return 4
}
be_key() { # be_key <tty> <tab> cr|esc|bs
  local p k
  if p=$(tmux_pane "$2"); then
    k=$(tmux_key "$3") || return 4
    tmux_on "$1" "$p" && tmux send-keys -t "$p" "$k" 2>/dev/null || return 4; return 0
  fi
  [ "$(osa_session "$3" "$1" "$2")" = "TERM-SH-OK" ] || return 4
}

be_open() { # be_open <tab command> [<window id>|new|current|tmux:<session name>|split:<pane id>:v|h:<cells>] -> "<tab id> <tty> <window id>"
  # The tab is created with its command (see launch_command): nothing is typed into it. In the same script
  # the tab that was shown in that window and the tab, session and window that were in front are selected
  # again; the app is never activated. "tmux:<name>" starts a detached tmux session of that name instead
  # (no window, no focus change); the name is free (see be_tmux_name). "split:<pane id>:v|h:<cells>" opens the
  # session as a new pane right of (v) or under (h) that pane, with its command too, while the pane's tab holds
  # fewer than <cells> panes; the pane that was active in that tab is active again. A pane that is gone, or a tab
  # that is full by then (another launch was faster), gets a new tab in that pane's window instead.
  local out p t w
  case "${2:-}" in
    tmux:*)
      printf '%s' "${2#tmux:}" | grep -Eq '^[A-Za-z0-9_-]+$' || return 1   # a name from open --tmux only, never a pane's window id
      command -v tmux >/dev/null 2>&1 || return 1
      # A tmux server hands its own environment (the home that started it: HOME_ROOT, a session id, ...) to every
      # pane. Start from an empty one with only the login basics, as a new terminal tab does; the login shell of the
      # tab command builds the rest.
      out=$(tmux new-session -d -s "${2#tmux:}" -x 200 -y 50 -P -F '#{pane_id} #{pane_tty} #{session_id}' "$(tmux_env) $1" 2>/dev/null) || return 1
      read -r p t w <<EOF
$out
EOF
      [ -n "$p" ] && [ -n "$t" ] || return 1
      printf 'tmux:%s %s tmux:%s\n' "$p" "${t#/dev/}" "$w"
      return 0 ;;
  esac
  out=$(osascript - "$1" "${2:-current}" <<'OSA'
on run argv
  set launchCmd to item 1 of argv
  set placeAt to item 2 of argv
  tell application "iTerm2"
    -- what is in front now, to give the focus back after the new tab exists
    set hadFront to false
    if (count of windows) > 0 then
      try
        set frontW to current window
        -- with no key window (the last one in front was closed) there is no current window: take the first
        if frontW is missing value then set frontW to window 1
        -- by id: "current window" would name the new window once it exists
        set frontW to window id (id of frontW)
        set frontT to current tab of frontW
        set frontS to current session of frontT
        set hadFront to true
      end try
    end if
    set splitAt to missing value
    if placeAt starts with "split:" then
      set AppleScript's text item delimiters to ":"
      set parts to text items of placeAt
      set AppleScript's text item delimiters to ""
      set w to missing value
      repeat with ww in windows
        repeat with tt0 in tabs of ww
          repeat with ss in sessions of tt0
            if (id of ss) is (item 2 of parts) then
              set w to window id (id of ww)
              if (count of sessions of tt0) < ((item 4 of parts) as integer) then
                set splitAt to ss
                set splitT to tt0
              end if
            end if
          end repeat
        end repeat
      end repeat
      if w is missing value then set placeAt to "current"
    end if
    if splitAt is not missing value then
      set shownT to current tab of w
      set shownS to current session of splitT
      if (item 3 of parts) is "v" then
        tell splitAt to set s to (split vertically with default profile command launchCmd)
      else
        tell splitAt to set s to (split horizontally with default profile command launchCmd)
      end if
      try
        tell shownS to select
      end try
      try
        tell shownT to select
      end try
    else if (count of windows) = 0 or placeAt is "new" then
      set w to (create window with default profile command launchCmd)
      set s to current session of current tab of w
    else if placeAt starts with "split:" then
      set shownT to current tab of w
      tell w
        set t to (create tab with default profile command launchCmd)
      end tell
      set s to current session of t
      try
        tell shownT to select
      end try
    else
      if placeAt is "current" then
        set w to current window
        if w is missing value then set w to window 1
      else
        set w to window id (placeAt as integer)
      end if
      set shownT to current tab of w
      tell w
        set t to (create tab with default profile command launchCmd)
      end tell
      set s to current session of t
      try
        tell shownT to select
      end try
    end if
    -- the session of a new window can be unready for a moment: wait until it answers
    set ready to false
    repeat 50 times
      -- a session that is not ready can also answer with a missing tty instead of an error
      try
        set tt to tty of s
        if tt is not missing value and (tt as text) is not "" then
          set tt to tt as text
          set ready to true
          exit repeat
        end if
      end try
      delay 0.2
    end repeat
    if not ready then error "the new session did not become ready"
    -- give the focus back last: a new window takes the front a moment after it is created
    if hadFront then
      -- a new window becomes the front one only after its creation has settled: selecting sooner is undone
      if (id of w) is not (id of frontW) then delay 1
      -- each step on its own: one that fails must not skip the others
      try
        tell frontW to select
      end try
      try
        tell frontT to select
      end try
      try
        tell frontS to select
      end try
    end if
    return (id of s) & " " & tt & " " & (id of w)
  end tell
end run
OSA
) || return 1
  printf '%s\n' "${out/\/dev\//}"
}

be_tabs() { # -> "<tab id> <tty> <window id>" for every live session (iTerm2 tabs, then tmux panes); rc 1 when the tabs cannot be read
  local run out
  run=$(osascript -e 'application "iTerm2" is running' 2>/dev/null) || return 1
  [ "$run" = true ] || { tmux_tabs; return 0; }
  out=$(osascript <<'OSA'
set out to ""
tell application "iTerm2"
  repeat with w in windows
    repeat with t in tabs of w
      repeat with s in sessions of t
        set out to out & (id of s) & " " & (tty of s) & " " & (id of w) & linefeed
      end repeat
    end repeat
  end repeat
end tell
return out
OSA
) || return 1
  printf '%s\n' "$out" | sed 's#/dev/##'
  tmux_tabs
}

tmux_titles() { # -> "tmux:<pane id> TAB <session name>": the name the owner attaches to (tmux attach -t <name>)
  command -v tmux >/dev/null 2>&1 || return 0
  tmux list-panes -a -F 'tmux:#{pane_id}	#{session_name}' 2>/dev/null
  return 0
}

be_titles() { # -> "<tab id> TAB <title>" for every live session, the title as iTerm2 shows it; rc 1 when unreadable
  # (the separator is set outside the tell block: inside it, "tab" names iTerm2's tab class)
  # A title set on the tab (iterm-name.py) is what the tab shows; else the session's own title.
  local run
  run=$(osascript -e 'application "iTerm2" is running' 2>/dev/null) || return 1
  [ "$run" = true ] || { tmux_titles; return 0; }
  osascript <<'OSA' || return 1
set out to ""
set sep to ASCII character 9
tell application "iTerm2"
  repeat with w in windows
    repeat with t in tabs of w
      repeat with s in sessions of t
        set n to ""
        try
          tell s to set n to (variable named "tab.titleOverride")
        end try
        if n is missing value or n is "" then set n to (name of s)
        set out to out & (id of s) & sep & n & linefeed
      end repeat
    end repeat
  end repeat
end tell
return out
OSA
  tmux_titles
}

be_tags() { # -> "<tab id> TAB <place>" for every iTerm2 session that carries the tag user.home_place; rc 1 when unreadable
  # (the tag is a session variable any home's term.sh sets when it opens a tab: every home reads the same place)
  local run
  run=$(osascript -e 'application "iTerm2" is running' 2>/dev/null) || return 1
  [ "$run" = true ] || return 0
  osascript <<'OSA' || return 1
set out to ""
set sep to ASCII character 9
tell application "iTerm2"
  repeat with w in windows
    repeat with t in tabs of w
      repeat with s in sessions of t
        tell s to set v to (variable named "user.home_place")
        if v is not missing value and v is not "" then set out to out & (id of s) & sep & v & linefeed
      end repeat
    end repeat
  end repeat
end tell
return out
OSA
}
be_tag() { # be_tag <tty> <tab id> <place> [layout]: set the session variables user.home_place and, given, user.home_layout
  # (nothing is typed); tmux panes are skipped
  tmux_pane "$2" >/dev/null && return 0
  [ "$(osascript - "/dev/$1" "$2" "$3" "${4:-}" <<'OSA' 2>/dev/null
on run argv
  tell application "iTerm2"
    repeat with w in windows
      repeat with t in tabs of w
        repeat with s in sessions of t
          if (tty of s) is (item 1 of argv) and (id of s) is (item 2 of argv) then
            tell s to set variable named "user.home_place" to (item 3 of argv)
            if (item 4 of argv) is not "" then tell s to set variable named "user.home_layout" to (item 4 of argv)
            return "TERM-SH-OK"
          end if
        end repeat
      end repeat
    end repeat
  end tell
  return "TERM-SH-NOTFOUND"
end run
OSA
)" = TERM-SH-OK ]
}
iterm_py() { # -> the Python with the iterm2 module that term.iterm_python names (.local/config); rc 1 when none
  local py
  py=$(local_cfg term.iterm_python); case "$py" in "~/"*) py="$HOME/${py#\~/}" ;; esac
  [ -n "$py" ] && [ -x "$py" ] || return 1
  printf '%s\n' "$py"
}
be_move() { # be_move <anchor tty|new> <tty> [first|pane]: move a tab by the iTerm2 Python API (term.iterm_python); rc 3 = no mover
  # pane: a tab split into panes is not refused: only the pane on <tty> moves (into a new tab of the anchor's window)
  local py
  py=$(iterm_py) || return 3
  case "$1$2" in tmux:*) return 3 ;; esac
  # bounded: a refused or hung API call never blocks the caller for long
  perl -e 'alarm shift; exec @ARGV' "${TERM_SH_MOVE_WAIT:-30}" "$py" -I "$TERM_SH_DIR/iterm-move.py" "$1" "$2" ${3:+"--$3"}
}
be_layout() { # be_layout plan|move|order ...: pane grids and tab order by the iTerm2 Python API (iterm-layout.py); rc 3 = no mover
  local py
  py=$(iterm_py) || return 3
  perl -e 'alarm shift; exec @ARGV' "${TERM_SH_MOVE_WAIT:-30}" "$py" -I "$TERM_SH_DIR/iterm-layout.py" "$@"
}
be_name() { # be_name <tty> <window name|-> <tab name|->: set the titles by the iTerm2 Python API (iterm-name.py); rc 3 = no namer
  local py
  py=$(iterm_py) || return 3
  perl -e 'alarm shift; exec @ARGV' "${TERM_SH_MOVE_WAIT:-30}" "$py" -I "$TERM_SH_DIR/iterm-name.py" "$1" "$2" "$3"
}
be_name_later() { # be_name_later <tty> <tab name> <seconds>: a detached one-shot check of the tab's title (iterm-name.py --wait);
  # it waits for the agent to show its name and sets it only when it does not; output to .local/names.log. rc 3 = no namer
  local py
  py=$(iterm_py) || return 3
  perl -MPOSIX -e 'exit 0 if fork; POSIX::setsid(); alarm shift; exec @ARGV' "$(( $3 + ${TERM_SH_MOVE_WAIT:-30} ))" \
    "$py" -I "$TERM_SH_DIR/iterm-name.py" --wait "$3" "$1" - "$2" </dev/null >>"$LOCAL_DIR/names.log" 2>&1
}
be_namer() { # be_namer <command> <place> <its folders>: a short window name from the command term.name_window names
  perl -e 'alarm shift; exec @ARGV' "${TERM_SH_NAMER_WAIT:-20}" "$1" "$2" "$3" < /dev/null 2>/dev/null
}
be_fit_window() { # be_fit_window <window id>: the window fills the usable area of the main screen (a grid needs the room); rc 1 when not
  local b
  iterm_running || return 1
  # the main screen's frame and visible frame (without the menu bar and the Dock), read through AppKit: no permission needed
  b=$(osascript -l JavaScript -e 'ObjC.import("AppKit"); var s = $.NSScreen.screens.objectAtIndex(0), f = s.frame, v = s.visibleFrame;
    [v.origin.x, f.size.height - v.origin.y - v.size.height, v.origin.x + v.size.width, f.size.height - v.origin.y].map(Math.round).join(" ")' 2>/dev/null) || return 1
  printf '%s' "$b" | grep -Eq '^-?[0-9]+ -?[0-9]+ -?[0-9]+ -?[0-9]+$' || return 1
  case "$1" in ""|*[!0-9]*) return 1 ;; esac
  # shellcheck disable=SC2086 # four numbers
  osascript - "$1" $b <<'OSA' >/dev/null 2>&1
on run argv
  tell application "iTerm2" to set bounds of (window id ((item 1 of argv) as integer)) to {(item 2 of argv) as integer, (item 3 of argv) as integer, (item 4 of argv) as integer, (item 5 of argv) as integer}
end run
OSA
}
be_front_window() { # -> id of the frontmost window
  iterm_running || return 1
  osascript -e 'tell application "iTerm2" to return id of current window' 2>/dev/null
}

be_procs() { ps -axo pid=,tty=,command= 2>/dev/null; }          # -> "<pid> <tty> <command>"
be_pid_cmd() { local c; c=$(ps -ww -p "$1" -o command= 2>/dev/null) || return 1; [ -n "$c" ] || return 1; printf '%s\n' "$c"; }
be_pid_tty() { ps -p "$1" -o tty= 2>/dev/null | tr -d ' '; }
be_pid_ppid() { ps -p "$1" -o ppid= 2>/dev/null | tr -d ' '; }
be_self_pid() { echo $$; }   # this script's own process: the start of the walk to the calling session
be_pid_env() { ps eww -o command= -p "$1" 2>/dev/null; }   # -> the command line, then its environment (own processes)
be_pid_cwd() { lsof -a -p "$1" -d cwd -Fn 2>/dev/null | sed -n 's/^n//p' | head -1; }
be_kill() { kill -TERM "$1"; }
be_codex_tabs() { ps -axo pid=,tty=,command= 2>/dev/null | awk '{ n = split($3, q, "/"); if (q[n] == "codex" && $2 ~ /^ttys?[0-9]+$/) print $1, $2 }'; }   # "<pid> <tty>" per codex process on a tab
be_ps_tree() { ps -ww -axo pid=,ppid=,command= 2>/dev/null; }   # -> "<pid> <ppid> <command>"
be_tmux_name() { # be_tmux_name <base> -> a tmux session name not in use: <base>, else <base>-2, <base>-3, ...
  local n=1 c=$1
  while tmux has-session -t "=$c" 2>/dev/null; do n=$((n + 1)); c="$1-$n"; done
  printf '%s\n' "$c"
}
be_mem_free() { memory_pressure -Q 2>/dev/null | awk -F': *' '/free percentage/ { gsub(/%/, "", $2); print $2 }'; }
be_sleep() { sleep "$1"; }
be_uuid() { uuidgen | tr 'A-Z' 'a-z'; }
be_codex_threads() { # be_codex_threads <codex home> -> "id US created_at US archived US source US cwd" per thread; rc 1 when unreadable
  local db
  db=$(ls -t "$1"/state_*.sqlite 2>/dev/null | head -1)
  [ -n "$db" ] || return 1
  sqlite3 -readonly -separator "$US" "$db" 'select id, created_at, archived, source, cwd from threads' 2>/dev/null
}

be_codex_title() { # be_codex_title <codex home> <thread id> -> the thread's title; rc 1 when unreadable
  local db
  case "$2" in ''|*[!0-9A-Za-z-]*) return 1 ;; esac
  db=$(ls -t "$1"/state_*.sqlite 2>/dev/null | head -1)
  [ -n "$db" ] || return 1
  sqlite3 -readonly "$db" "select coalesce(nullif(name, ''), title) from threads where id = '$2'" 2>/dev/null
}

be_codex_turn() { # be_codex_turn <thread id> -> idle | busy, from the thread's rollout file; rc 1 when it cannot be read
  # Codex draws no busy marker while a turn streams, so its own log decides: the last of task_started,
  # task_complete and turn_aborted. A thread with no turn yet is idle.
  local f last
  case "$1" in ''|*[!0-9A-Za-z-]*) return 1 ;; esac
  f=$(find "${CODEX_HOME:-$HOME/.codex}/sessions" -name "rollout-*-$1.jsonl" 2>/dev/null | head -1)
  [ -n "$f" ] && [ -r "$f" ] || return 1
  last=$(grep -oE '"type":"(task_started|task_complete|turn_aborted)"' "$f" 2>/dev/null | tail -1) || last=""
  case "$last" in *task_started*) echo busy ;; *) echo idle ;; esac
}

if [ "${TERM_SH_BACKEND:-real}" = "fake" ]; then
  . "$TERM_SH_DIR/../tests/stubs/term-fake"
fi

# ------------------------------------------------------------------ small helpers

shq() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }
now_utc() { date -u +%Y-%m-%dT%H:%M:%SZ; }

need_helpers() { # need_helpers [claude]: "claude" marks a verb that launches or reopens Claude Code tabs only
  [ "$(cfg terminal_helpers off)" = "on" ] || die 3 "terminal_helpers is not 'on' in .local/config; nothing is opened or typed"
  [ "${1:-}" = claude ] && { [ "$(cfg launch.command claude)" = codex ] || [ -n "${CODEX_THREAD_ID:-}" ]; } \
    && die 3 "open, freeze and thaw launch or reopen Claude Code tabs only, so they do not run in a Codex session or with launch.command=codex; nothing is opened or typed"
  command -v jq >/dev/null 2>&1 || die 3 "jq is required"
}

pid_alive_as() { # pid_alive_as <pid> <match>: the PID runs and its command line contains <match>
  local c
  [ -n "$1" ] && [ "$1" != "null" ] || return 1
  c=$(be_pid_cmd "$1") || return 1
  case "$c" in *"$2"*) return 0 ;; esac
  return 1
}

pid_kill() { # pid_kill <pid> <match>: TERM one exact PID, only when its command line still matches
  local c
  case "$1" in ''|*[!0-9]*) note "refusing to signal '$1': not a PID"; return 3 ;; esac
  c=$(be_pid_cmd "$1") || { note "PID $1 is already gone"; return 0; }
  case "$c" in
    *"$2"*) be_kill "$1" ;;
    *) note "refusing to signal PID $1: its command line does not match '$2'"; return 3 ;;
  esac
}

session_helpers() { # session_helpers <session pid> -> "<pid> <command>" per helper of that session (rule 18)
  # A helper is a process below the session whose command, or that of a process between it and the session,
  # matches term.helpers_re (extended regex, case-insensitive; default: a Playwright browser or an MCP server).
  local re
  re=$(cfg term.helpers_re 'playwright|mcp|modelcontextprotocol')
  [ -n "$re" ] && [ -n "$1" ] || return 0
  be_ps_tree | awk -v root="$1" -v re="$re" '
    { p = $1; pp[p] = $2; c = $0; sub(/^[[:space:]]*[0-9]+[[:space:]]+[0-9]+[[:space:]]+/, "", c); cmd[p] = c; ids[NR] = p }
    END { re = tolower(re)
      for (i = 1; i <= NR; i++) { p = ids[i]; m = 0; q = p; d = 0
        while (q != "" && q != root && q + 0 > 1 && d < 64) { if (tolower(cmd[q]) ~ re) m = 1; q = pp[q]; d++ }
        if (q == root && m) print p " " cmd[p] } }'
}

stop_helpers() { # stop_helpers <session_helpers output>: after the session is gone, TERM each helper that still runs
  # with the very same command line (exact PID; a reused PID runs another command and is left alone)
  local p c n=0
  [ -n "$1" ] || return 0
  be_sleep "$SETTLE"
  while read -r p c; do
    [ -n "$p" ] || continue
    [ "$(be_pid_cmd "$p" 2>/dev/null)" = "$c" ] || continue
    pid_kill "$p" "$c" 2>/dev/null && n=$((n + 1))
  done <<EOF
$1
EOF
  [ "$n" = 0 ] || note "stopped $n helper process(es) the session left running"
  return 0
}

wait_pid_gone() { # wait_pid_gone <pid> <match> <seconds>
  local end=$((SECONDS + $3))
  while pid_alive_as "$1" "$2"; do
    [ $SECONDS -ge $end ] && return 1
    be_sleep "$POLL"
  done
  return 0
}

# ------------------------------------------------------------------ registry (.local/registry.json)

reg_unlock() {
  if [ "$LOCK_HELD" = 1 ]; then rm -f "$LOCK/pid"; rmdir "$LOCK" 2>/dev/null; LOCK_HELD=0; fi
}
trap 'reg_unlock; freeze_unlock' EXIT

reg_lock() { # never steals: a lock left by a crashed run is reported, not removed
  local end=$((SECONDS + LOCK_TIMEOUT))
  mkdir -p "$LOCAL_DIR"
  until mkdir "$LOCK" 2>/dev/null; do
    if [ $SECONDS -ge $end ]; then
      note "registry is locked ($LOCK, holder pid $(cat "$LOCK/pid" 2>/dev/null || echo '?')); remove it by hand only if that process is gone"
      return 1
    fi
    sleep 0.05
  done
  LOCK_HELD=1
  echo $$ > "$LOCK/pid"
}

reg_write() { # reg_write <jq args...>: apply a jq program to the registry; caller holds the lock
  local tmp cur=$REG
  [ -f "$cur" ] || cur=/dev/null
  tmp=$(mktemp "$LOCAL_DIR/registry.json.XXXXXX") || return 1
  if { [ "$cur" = /dev/null ] && echo '[]' || cat "$cur"; } | jq "$@" > "$tmp" 2>/dev/null &&
     jq -e 'type == "array"' "$tmp" >/dev/null 2>&1; then
    mv "$tmp" "$REG"
  else
    rm -f "$tmp"; return 1
  fi
}

reg_update() { # reg_update <jq args...>: lock, write, unlock
  reg_lock || return 1
  reg_write "$@"; local rc=$?
  reg_unlock
  return $rc
}

reg_read() { # reg_read <jq args...> over the registry (an empty list when absent)
  if [ -f "$REG" ]; then jq "$@" "$REG"; else echo '[]' | jq "$@"; fi
}

reg_set() { # reg_set <session_id> <jq object expression> [jq args...]
  local sid=$1 expr=$2; shift 2
  reg_update --arg sid "$sid" "$@" "map(if .session_id == \$sid then . + ($expr) else . end)"
}

# ------------------------------------------------------------------ reading a screen

nonblank() { grep -v '^[[:space:]]*$'; }
screen_tail() { printf '%s\n' "$1" | nonblank | tail -n "${2:-15}"; }

has_dialog() { # a question or a notice with options; Codex draws its keys in lower case ("enter confirm · esc skip")
  screen_tail "$1" 15 | grep -qE -e '(Enter|enter) to (select|confirm)' -e '(Esc|esc) to (cancel|close)' -e '^[[:space:]]*enter [a-z]+ .{1,4}esc [a-z]+[[:space:]]*$'
}
has_headsup() { screen_tail "$1" 15 | grep -q '0: Dismiss'; }
is_busy() { screen_tail "$1" 12 | grep -qi 'esc to interrupt'; }
bg_count() { screen_tail "$1" 6 | grep -oE '[0-9]+ (shells?|background tasks?)' | head -1 | awk '{ print $1 + 0 }'; }
bg_listed() { screen_tail "$1" 6 | grep -qE '[0-9]+ background tasks?'; }   # this Claude Code lists them at /exit

box_raw() { # box_raw <screen> -> the input box's lines as drawn, prompt character removed; rc 1 when no box is drawn
  # Claude Code: the lines between the last two rules, the first one starting with the prompt; a draft taller
  # than the box draws its top rule as "─── ↑ N more ───" and the first line shown is no prompt line (the
  # rule itself is printed first, so the text is never mistaken for the whole draft). Codex: the last
  # "›" line near the bottom down to the last blank line above the footer; a "› 1." line is a dialog
  # option, never a box.
  printf '%s\n' "$1" | LC_ALL=C awk -v R="$RULE" -v P="$PROMPT" -v C="$CODEX_PROMPT" -v U="$UPARROW" '
    { L[NR] = $0 }
    function strip(s) { sub(/^[ \t]+/, "", s); return s }
    END {
      while (NR > 0 && L[NR] ~ /^[ \t]*$/) NR--
      r1 = 0; r2 = 0
      for (i = NR; i >= 1; i--) { s = strip(L[i])
        if (index(s, R) == 1) { if (!r2) r2 = i; else { r1 = i; break } } }
      if (r1 && r2) { s = strip(L[r1 + 1]); t = strip(L[r1])
        more = (t ~ (U " [0-9]+ more"))
        if (index(s, P) == 1 || more) {
          if (more) print t
          for (i = r1 + 1; i < r2; i++) { s = L[i]; if (i == r1 + 1 && index(strip(s), P) == 1) { s = strip(s); s = substr(s, length(P) + 1) } print s }
          exit 0 } }
      # no rules: a prompt line near the bottom and every line under it (its end is not drawn, so a line
      # under it may belong to the draft: more text read only makes the probe refuse, never pass)
      for (i = NR; i >= 1 && i > NR - 8; i--) { s = strip(L[i])
        if (index(s, P) == 1) { print substr(s, length(P) + 1); for (j = i + 1; j <= NR; j++) print L[j]; exit 0 } }
      # Codex: the composer runs from its "›" line down to the last blank line above the footer; blank lines
      # inside a draft are part of it. No blank line under the "›" line: its end is unknown, so no box
      for (i = NR; i >= 1 && i > NR - 12; i--) { s = strip(L[i])
        if (index(L[i], C) == 1) {
          s = substr(L[i], length(C) + 1); if (strip(s) ~ /^[0-9]+\./) exit 1
          k = 0; for (j = NR; j > i; j--) if (L[j] ~ /^[ \t]*$/) { k = j; break }
          if (!k) exit 1
          print s
          for (j = i + 1; j < k; j++) print L[j]
          exit 0 } }
      exit 1
    }'
}

box_text() { # box_text <screen> -> input box text with all spaces removed; rc 1 when no box is drawn
  local raw
  raw=$(box_raw "$1") || return 1
  norm "$raw"
}

box_lines() { # box_lines <screen> -> the box text as typed: each line trimmed, blank lines dropped; rc 1 when no box
  local raw
  raw=$(box_raw "$1") || return 1
  printf '%s\n' "$raw" | LC_ALL=C sed "s/$NBSP/ /g; s/^[[:space:]]*//; s/[[:space:]]*\$//" | nonblank
  return 0   # an empty box is a box
}

vim_normal() { screen_tail "$1" 6 | grep -q -e '-- NORMAL --' -e '-- VISUAL'; }   # a typed "x" would delete text there

dialog_question() { # dialog_question <screen> -> the question text above the first option
  printf '%s\n' "$1" | LC_ALL=C awk -v R="$RULE" -v P="$PROMPT" '
    function trim(s) { sub(/^[ \t]+/, "", s); if (index(s, P) == 1) s = substr(s, length(P) + 1); sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    { L[NR] = $0 }
    END {
      o = 0; for (i = 1; i <= NR; i++) if (trim(L[i]) ~ /^1\.[ \t]/) o = i
      if (!o) exit 1
      st = 1; for (i = o - 1; i >= 1; i--) { s = L[i]; sub(/^[ \t]+/, "", s); if (index(s, R) == 1) { st = i + 1; break } }
      out = ""; for (i = st; i < o; i++) { s = trim(L[i]); if (s != "") out = (out == "" ? s : out " " s) }
      print out
    }'
}

is_checkbox_dialog() { # is_checkbox_dialog <screen>: rc 0 when the options are checkboxes ("1. [ ] Apple")
  printf '%s\n' "$1" | LC_ALL=C awk -v P="$PROMPT" '
    { s = $0; sub(/^[ \t]+/, "", s); if (index(s, P) == 1) s = substr(s, length(P) + 1); sub(/^[ \t]+/, "", s)
      if (s ~ /^[0-9]+\.[ \t]+\[[^]]*\]/) f = 1 }
    END { exit !f }'
}

freetext_row() { # freetext_row <screen> -> number of the dialog row that takes free text
  printf '%s\n' "$1" | LC_ALL=C awk -v P="$PROMPT" '
    { s = $0; sub(/^[ \t]+/, "", s); if (index(s, P) == 1) s = substr(s, length(P) + 1); sub(/^[ \t]+/, "", s)
      if (s ~ /^[0-9]+\.[ \t]+(Type something|Other)/) { split(s, a, "."); n = a[1] } }
    END { if (n == "") exit 1; print n }'
}

# ------------------------------------------------------------------ resolving a target (rule 1)

T_TTY=""; T_TAB=""; T_SID=""; T_PID=""; T_MATCH=""; T_ISSUE=""; T_CLOSED=""; T_REG=0; T_ALIVE=0
T_ADOPTED=0; ADOPT_NEW=0; ADOPT_RESUME=""; T_KIND=claude; T_MOVED=""; T_ROLE=worker

load_entry() { # load_entry <json object>
  T_SID=$(printf '%s' "$1" | jq -r '.session_id // ""')
  T_TTY=$(printf '%s' "$1" | jq -r '.tty // ""')
  T_TAB=$(printf '%s' "$1" | jq -r '.tab // ""')
  T_PID=$(printf '%s' "$1" | jq -r '.pid // ""')
  T_MATCH=$(printf '%s' "$1" | jq -r '.match // ""')
  T_ISSUE=$(printf '%s' "$1" | jq -r '.issue // ""')
  T_CLOSED=$(printf '%s' "$1" | jq -r '.closed // ""')
  T_ADOPTED=$(printf '%s' "$1" | jq -r 'if .adopted == true then 1 else 0 end')
  T_KIND=$(printf '%s' "$1" | jq -r '.kind // "claude"')
  T_MOVED=$(printf '%s' "$1" | jq -r '.moved_from // ""')
  T_ROLE=$(printf '%s' "$1" | jq -r '.role // "worker"')
  T_LOST=$(printf '%s' "$1" | jq -r '.lost // ""')
  T_REG=1
}

resolve() { # resolve <target> [any]: sets T_*; "any" also accepts a closed registry entry
  local target=$1 mode=${2:-open} entry n live
  T_TTY=""; T_TAB=""; T_SID=""; T_PID=""; T_MATCH=""; T_ISSUE=""; T_CLOSED=""; T_REG=0; T_ALIVE=0
  T_ADOPTED=0; T_KIND=claude; T_MOVED=""; T_ROLE=worker; T_LOST=""
  case "$target" in
    /dev/tty*|tty*)
      T_TTY=${target#/dev/}
      case "$T_TTY" in *[!A-Za-z0-9]*) die 2 "not a tty: '$target'" ;; esac
      entry=$(reg_read -c --arg t "$T_TTY" '[.[] | select(.tty == $t and .closed == null)] | last // empty')
      [ -n "$entry" ] && load_entry "$entry" ;;
    *)
      if printf '%s' "$target" | grep -Eq '^[0-9a-fA-F-]{8,}$'; then
        n=$(reg_read --arg s "$target" '[.[] | select(.session_id | startswith($s))] | length')
        [ "$n" = 1 ] || die 4 "session id '$target' matches $n registry entries"
        load_entry "$(reg_read -c --arg s "$target" '.[] | select(.session_id | startswith($s))')"
      else
        die 2 "address a tab by tty or session id, never by title ('$target')"
      fi ;;
  esac
  if [ "$T_REG" = 1 ] && [ -n "$T_CLOSED" ]; then
    [ "$mode" = any ] && return 0
    die 3 "session $T_SID was closed at $T_CLOSED"
  fi
  [ -z "$T_LOST" ] || die 3 "session $T_SID was lost at $T_LOST (its tab and process were gone); reopen it with 'term.sh reopen $T_SID'"
  [ -n "$T_TTY" ] || die 4 "session $T_SID has no tty yet"
  live=$(be_tabs | awk -v t="$T_TTY" '$2 == t && !f { print $1; f = 1 }')
  [ -n "$live" ] || die 4 "no live tab on $T_TTY"
  if [ -n "$T_TAB" ] && [ "$live" != "$T_TAB" ]; then
    die 4 "tab on $T_TTY is $live, not the recorded $T_TAB (tty reused)"
  fi
  T_TAB=$live
  if [ -n "$T_PID" ]; then
    if be_pid_cmd "$T_PID" >/dev/null; then
      if [ "$(be_pid_tty "$T_PID")" != "$T_TTY" ] || ! pid_alive_as "$T_PID" "$T_MATCH"; then
        die 3 "PID $T_PID is not the recorded session on $T_TTY (PID reused); refusing"
      fi
      T_ALIVE=1
    fi
  fi
  return 0
}

# ------------------------------------------------------------------ adopting the owner's own tab (rule 15)

adopt_target() { # adopt_target <target>: after resolve; verify a tab the owner opened by hand
  local name pids n cmd sid cwd sf s_sid s_status s_cwd s_name prof s_pdir ct
  case "$1" in /dev/tty*|tty*) ;; *) die 2 "--adopt needs an explicit tty, not '$1'" ;; esac
  if [ "$T_REG" = 1 ]; then
    [ "$T_ADOPTED" = 1 ] || die 2 "the tab on $T_TTY is in this home's registry already; drop --adopt"
    return 0
  fi
  name=$(launch_name)
  pids=$(tty_pids "$T_TTY" "$name")
  n=$(printf '%s\n' "$pids" | grep -c .)
  if [ "$n" = 0 ] && [ -n "$(tty_pids "$T_TTY" codex)" ]; then   # a Codex tab: adopted only with a thread id
    name=codex; T_KIND=codex
    pids=$(tty_pids "$T_TTY" codex)
    n=$(printf '%s\n' "$pids" | grep -c .)
  fi
  [ "$n" = 0 ] && die 4 "no $name process runs on $T_TTY; nothing to adopt"
  [ "$n" = 1 ] || die 3 "$n $name processes run on $T_TTY; not guessing which one"
  case "$pids" in *[!0-9]*) die 3 "not a PID: '$pids'" ;; esac
  cmd=$(be_pid_cmd "$pids") || die 4 "PID $pids on $T_TTY is gone"
  [ "$(printf '%s\n' "$cmd" | awk '{ n = split($1, p, "/"); print p[n] }')" = "$name" ] ||
    die 3 "PID $pids does not run $name ('$cmd'); refusing"
  [ "$(be_pid_tty "$pids")" = "$T_TTY" ] || die 3 "PID $pids is not on $T_TTY; refusing"
  be_screen "$T_TTY" "$T_TAB" >/dev/null || die 4 "the screen of the tab on $T_TTY cannot be read"
  if [ "$T_KIND" = codex ]; then
    ct=$(codex_thread "$T_TTY" "$pids") ||
      die 3 "the Codex tab on $T_TTY has no thread id (no record that matches the live tab); it is listed only and nothing is typed"
    T_SID=${ct%%"$US"*}; T_MATCH=$cmd; T_PID=$pids; T_ALIVE=1; T_ADOPTED=1; ADOPT_NEW=1
    ADOPT_RESUME=$(codex_resume_line "${ct#*"$US"}" "$T_SID")
    return 0
  fi
  sid=$(cmdline_sid "$cmd")
  case " $cmd " in *" --fork-session "*) sid="" ;; esac   # a fork runs under a new id: the session file names it
  cwd=$(be_pid_cwd "$pids")
  T_PID=$pids; T_ALIVE=1; T_ADOPTED=1; ADOPT_NEW=1
  sf=$(session_of_pid "$pids") || sf=""
  IFS=$US read -r s_sid s_status s_cwd s_name prof s_pdir <<EOF
$sf
EOF
  [ -n "$cwd" ] || cwd=${s_cwd:-}
  if is_uuid "$sid"; then
    T_SID=$sid; T_MATCH=$sid
  elif is_uuid "${s_sid:-}"; then
    sid=$s_sid; T_SID=$sid; T_MATCH=$cmd   # the id comes from the session file; the command line is the match
  else
    sid=""; T_SID=$(be_uuid); T_MATCH=$cmd   # no session id: the exact command line is the match
  fi
  ADOPT_RESUME=$(resume_line "${cwd:-.}" "$cmd" "${prof:-}" "$sid") || ADOPT_RESUME=""
}

adopt_record() { # adopt_record: add the adopted tab to the registry with no issue; nothing is typed before this
  local entry
  [ "$ADOPT_NEW" = 1 ] || return 0
  entry=$(jq -nc --arg sid "$T_SID" --arg tty "$T_TTY" --arg tab "$T_TAB" --arg pid "$T_PID" \
    --arg cwd "$(be_pid_cwd "$T_PID")" --arg resume "$ADOPT_RESUME" --arg opened "$(now_utc)" \
    --arg match "$T_MATCH" --arg kind "$T_KIND" \
    '{session_id: $sid, tty: $tty, pid: ($pid | tonumber), cwd: $cwd, issue: null,
      resume: (if $resume == "" then null else $resume end), opened: $opened, closed: null,
      role: "owner", tab: $tab, match: $match, adopted: true}
     + (if $kind == "codex" then {kind: "codex"} else {} end)') || die 3 "could not build the registry entry; nothing was typed"
  reg_update --argjson e "$entry" '. + [$e]' || die 3 "registry write failed; nothing was typed"
  ADOPT_NEW=0
}

bind_issue() { # bind_issue <issue>: record the issue on an adopted entry once its check on that issue passed
  [ "$T_ADOPTED" = 1 ] && [ -n "$1" ] && [ -z "$T_ISSUE" ] || return 0
  reg_set "$T_SID" '{issue: ($n | tonumber)}' --arg n "$1" || note "registry not updated with issue #$1"
  T_ISSUE=$1
}

run_id() { printf '%s\n' "${T_MOVED:-$T_SID}"; }   # the id of the session's run on its issue: the id it started with

follow_session() { # follow_session <tty> <old id> <new id> <resume line>: the open entry of that tab takes the new id; rc 1 = not written
  reg_update --arg t "$1" --arg o "$2" --arg n "$3" --arg r "$4" '
    if any(.[]; .tty == $t and .closed == null and .session_id == $o)
    then map(if .tty == $t and .closed == null and .session_id == $o
             then . + {session_id: $n, resume: $r, moved_from: (.moved_from // $o)} else . end)
    else error("no open entry") end'
}

follow_live() { # after resolve: the recorded process still runs here and its session file names another id (as after /clear)
  local sf s_sid cwd line=""
  [ "$T_REG" = 1 ] && [ "$T_ALIVE" = 1 ] && [ "$T_KIND" = claude ] && [ "$ADOPT_NEW" = 0 ] || return 0
  sf=$(session_of_pid "$T_PID") || return 0
  s_sid=$(printf '%s' "$sf" | cut -d"$US" -f1)
  is_uuid "$s_sid" && [ "$s_sid" != "$T_SID" ] || return 0
  cwd=$(be_pid_cwd "$T_PID"); [ -n "$cwd" ] || cwd=$(printf '%s' "$sf" | cut -d"$US" -f3)
  # a tab this home opened keeps its recorded line, for the new id; an adopted tab's line is built again
  { [ "$T_ADOPTED" = 0 ] && line=$(moved_line "$(reg_read -r --arg s "$T_SID" '.[] | select(.session_id == $s) | .resume // empty')" "$T_SID" "$s_sid"); } ||
  line=$(resume_line "$cwd" "$(be_pid_cmd "$T_PID" | head -1)" "$(printf '%s' "$sf" | cut -d"$US" -f5)" "$s_sid" \
    "$(reg_read -r --arg s "$T_SID" '.[] | select(.session_id == $s) | .role // "worker"')") ||
    die 3 "the session on $T_TTY moved to a new id and no resume line can be built for it; nothing is typed"
  follow_session "$T_TTY" "$T_SID" "$s_sid" "$line" || die 3 "the registry could not be updated for the new session id on $T_TTY; nothing is typed"
  T_MOVED=$(run_id); T_SID=$s_sid
}

run_has_comment() { # run_has_comment <repo> <n> <run id>: 0 when the run has a home-log comment on the issue; 2 when unreadable
  local raw
  raw=$(gh api --paginate "repos/$1/issues/$2/comments?per_page=100" 2>/dev/null) || return 2
  printf '%s' "$raw" | jq -s -e --arg r "$3" \
    'any((add // [])[]; .body | startswith("<!-- home-log run=" + $r + " "))' >/dev/null
}

screen_now() { be_screen "$T_TTY" "$T_TAB" || die 4 "tab on $T_TTY is gone"; }
settle() { be_sleep "$SETTLE"; }

# ------------------------------------------------------------------ typing

type_text() { # type_text <text>: in chunks, never a newline
  local rest=$1 chunk
  while [ -n "$rest" ]; do
    chunk=${rest:0:$CHUNK}; rest=${rest:$CHUNK}
    be_type "$T_TTY" "$T_TAB" "$chunk" || die 4 "tab on $T_TTY is gone"
    settle
  done
}

norm() { printf '%s' "$1" | LC_ALL=C sed "s/$NBSP//g" | tr -d ' \t\r\n'; }

less_one_x() { # less_one_x <with> <without>: rc 0 when deleting one "x" of <with> gives <without> (the marker at the cursor)
  local w=$1 o=$2 i=0 n=${#1}
  [ $((${#2} + 1)) -eq "$n" ] || return 1
  while [ $i -lt "$n" ]; do
    [ "${w:$i:1}" = x ] && [ "${w:0:$i}${w:$((i + 1))}" = "$o" ] && return 0
    i=$((i + 1))
  done
  return 1
}

PROBE_BOX=""; PROBE_TEXT=""; PROBE_FILE=""
box_probe() { # box_probe <verb>: type one marker into the box, read it back, delete it; never erases text
  # Sets PROBE_BOX: empty (only the marker came back, nothing was shown before), suggestion (only the marker
  # came back over a dim suggestion or a placeholder, which the first key hides), draft (the marker was added
  # to text that stayed: an unsent draft), unsure (the box could not be read, never showed the marker or
  # changed in another way: nothing more is typed). rc 0 for empty and suggestion (the box is empty or
  # shows only that suggestion again), rc 3 otherwise. Every result goes to .local/box-log.jsonl with the
  # text shown; a draft's text is also saved in .local/drafts/. Busy tabs and dialogs are never probed.
  local verb=$1 scr r0 b0 b1 b2 i why=""
  PROBE_BOX=unsure; PROBE_TEXT=""; PROBE_FILE=""
  scr=$(screen_now)
  if has_dialog "$scr"; then why="a dialog is open"
  elif is_busy "$scr"; then why="a turn is running"
  elif [ "$T_KIND" = codex ] && [ "$(be_codex_turn "$T_SID" 2>/dev/null)" != idle ]; then
    why="a Codex turn is running, or its state cannot be read (Codex shows no busy marker on screen)"
  elif vim_normal "$scr"; then why="the box is in vim normal mode (a typed x would delete text)"
  elif ! r0=$(box_lines "$scr"); then why="no input box is drawn"
  fi
  if [ -n "$why" ]; then probe_log "$verb" "$why"; note "not probed on $T_TTY: $why"; return 3; fi
  PROBE_TEXT=$r0; b0=$(norm "$r0")
  be_type "$T_TTY" "$T_TAB" x || { probe_log "$verb" "the tab is gone"; return 3; }
  # a real terminal can redraw the box seconds after the key: wait until it shows something new
  b1=$b0
  for i in 1 2 3 4 5; do
    settle; scr=$(screen_now)
    has_dialog "$scr" && { probe_log "$verb" "a dialog opened during the probe"; note "a dialog opened on $T_TTY during the probe; nothing more typed"; return 3; }
    b1=$(box_text "$scr") || { b1=$b0; continue; }   # an unreadable box is never taken for an empty one
    [ "$b1" != "$b0" ] && break
  done
  if [ "$b1" = x ]; then
    if [ -z "$b0" ]; then PROBE_BOX=empty; else PROBE_BOX=suggestion; fi
  elif less_one_x "$b1" "$b0"; then
    PROBE_BOX=draft
  else   # the marker never showed, or the box changed in another way: no backspace, it could hit real text
    PROBE_BOX=unsure
    probe_log "$verb" "the box did not show the marker as expected"
    note "the probe on $T_TTY did not read back as expected; nothing more typed, check the box by eye (it may hold an x)"
    return 3
  fi
  be_key "$T_TTY" "$T_TAB" bs || { probe_log "$verb" "the tab is gone"; PROBE_BOX=unsure; return 3; }
  # wait until the marker is gone again, so nothing of the probe is left behind
  for i in 1 2 3 4 5; do
    settle; scr=$(screen_now)
    b2=$(box_text "$scr") || { b2=$'\001'; continue; }
    [ "$b2" != "$b1" ] && break
  done
  # pass only on a box read back now, with no dialog and no running turn on screen
  if has_dialog "$scr" || is_busy "$scr" || [ "$b2" = $'\001' ]; then
    PROBE_BOX=unsure
    probe_log "$verb" "the box could not be read back after the probe"
    note "the box on $T_TTY could not be read back after the probe (a dialog, a running turn or no box); nothing more typed"
    return 3
  fi
  if [ "$b2" != "$b0" ] && { [ "$PROBE_BOX" = draft ] || [ -n "$b2" ]; }; then
    # the draft (or the empty box) did not come back as it was: say so loudly, keep the tab
    PROBE_BOX=unsure
    probe_log "$verb" "the box differs after the probe"
    note "the box on $T_TTY differs after the probe; check it by eye; the text before the probe is in .local/box-log.jsonl"
    return 3
  fi
  probe_log "$verb" ""
  [ "$PROBE_BOX" = draft ] && return 3
  return 0
}

probe_log() { # probe_log <verb> <reason or empty>: one line per probe in .local/box-log.jsonl; a draft also gets its own file
  local ts
  ts=$(now_utc)
  mkdir -p "$LOCAL_DIR" 2>/dev/null || return 0
  if [ "$PROBE_BOX" = draft ] || { [ "$PROBE_BOX" = unsure ] && [ -n "$PROBE_TEXT" ]; }; then
    mkdir -p "$LOCAL_DIR/drafts" 2>/dev/null &&
      PROBE_FILE="$LOCAL_DIR/drafts/$(printf '%s' "$ts" | tr -d ':-')-$T_TTY.txt" &&
      printf '%s\n' "$PROBE_TEXT" > "$PROBE_FILE" || PROBE_FILE=""
  fi
  jq -nc --arg t "$ts" --arg v "$1" --arg tty "$T_TTY" --arg s "$T_SID" --arg b "$PROBE_BOX" \
    --arg x "$PROBE_TEXT" --arg r "$2" --arg f "$PROBE_FILE" \
    '{time: $t, verb: $v, tty: $tty, session_id: $s, box: $b, text: $x, reason: (if $r == "" then null else $r end),
      saved: (if $f == "" then null else $f end)}' >> "$LOCAL_DIR/box-log.jsonl" 2>/dev/null || true
}

draft_refuse() { # draft_refuse <what is not done>: the probe found no empty box; report what it held and exit 3
  local one
  one=$(printf '%s' "$PROBE_TEXT" | tr '\n' ' ' | cut -c1-300)
  [ "$PROBE_BOX" = draft ] && printf 'draft: %s\n' "$one" >&2
  [ -n "$PROBE_FILE" ] && note "the text is saved in $PROBE_FILE"
  case "$PROBE_BOX" in
    draft) die 3 "an unsent draft is in the box on $T_TTY; $1 (box=draft)" ;;
    *) die 3 "the box on $T_TTY could not be proven empty; $1 (box=unsure)" ;;
  esac
}

close_with_draft() { # the only value that acts is refuse: a draft is never erased by close, park or freeze
  local v
  v=$(cfg term.close_with_draft refuse)
  [ "$v" = refuse ] || note "term.close_with_draft=$v is not supported; using refuse"
  echo refuse
}

submit() { # submit <text>: type into an empty box, press Enter, re-check once (rule 6)
  local want scr b
  want=$(norm "$1"); want=${want:0:30}
  local i lead=""
  # a "Heads up" notice takes a digit typed into the empty box as its choice (rule 4): a space goes first
  case "$1" in [0-9]*) has_headsup "$(screen_now)" && lead=" " ;; esac
  type_text "$lead$1"
  # a real terminal can redraw the box seconds after the keys: look a few times before deciding
  for i in 1 2 3 4 5; do
    scr=$(screen_now)
    has_dialog "$scr" && die 3 "a dialog opened while typing on $T_TTY; Enter not pressed"
    b=$(box_text "$scr") || die 3 "the input box on $T_TTY disappeared while typing; Enter not pressed"
    case "$b" in *"$want"*) break ;; esac
    settle
  done
  case "$b" in *"$want"*) ;; *) die 5 "the typed text did not reach the box on $T_TTY; Enter not pressed" ;; esac
  be_key "$T_TTY" "$T_TAB" cr
  for i in 1 2 3 4 5; do
    settle
    b=$(box_text "$(be_screen "$T_TTY" "$T_TAB" 2>/dev/null)") || return 0
    case "$b" in *"$want"*) ;; *) return 0 ;; esac
  done
  note "Enter was swallowed on $T_TTY; pressing it once more"
  be_key "$T_TTY" "$T_TAB" cr; settle
  b=$(box_text "$(be_screen "$T_TTY" "$T_TAB" 2>/dev/null)") || return 0
  case "$b" in *"$want"*) die 5 "Enter swallowed twice on $T_TTY; the text is still in the box" ;; esac
  return 0
}

login_dialog_re() { cfg term.login_dialog_re 'log[ -]?in|sign[ -]?in|authenticat|session (has )?expired|re-?auth'; }

login_row() { # login_row <screen> -> free-text row of an open login dialog; rc 1 otherwise
  local q
  has_dialog "$1" || return 1
  q=$(dialog_question "$1") || return 1
  printf '%s\n' "$q" | grep -Eqi -- "$(login_dialog_re)" || return 1
  freetext_row "$1"
}

dialog_row() { # dialog_row <screen> -> free-text row of any open dialog; rc 1 otherwise
  has_dialog "$1" || return 1
  freetext_row "$1"
}

count_in() { # count_in <haystack> <needle> -> how often the needle occurs
  TS_HAY=$1 TS_NEEDLE=$2 LC_ALL=C awk 'BEGIN { h = ENVIRON["TS_HAY"]; n = ENVIRON["TS_NEEDLE"]; c = 0
    if (n != "") while ((i = index(h, n)) > 0) { c++; h = substr(h, i + length(n)) }
    print c }'
}

answer_freetext() { # answer_freetext <row fn> <row> <text>: type into the free-text row (rules 7 and 16)
  local scr row want before
  scr=$(screen_now)   # read again right before typing: the dialog may have changed or closed
  row=$("$1" "$scr") || return 1
  [ "$row" = "$2" ] || return 1
  be_type "$T_TTY" "$T_TAB" "$row"; settle
  scr=$(screen_now)
  has_dialog "$scr" || die 3 "the dialog on $T_TTY closed before the answer was typed"
  want=$(norm "$3")
  before=$(count_in "$(norm "$scr")" "$want")
  type_text "$3"
  scr=$(screen_now)
  has_dialog "$scr" || die 3 "the dialog on $T_TTY closed while the answer was typed; Enter not pressed"
  [ "$(count_in "$(norm "$scr")" "$want")" -gt "$before" ] ||
    die 3 "the answer did not appear in the free-text row on $T_TTY; Enter not pressed"
  be_key "$T_TTY" "$T_TAB" cr; settle
}

trivial_check() { # trivial_check <command>: rc 0 when the check proves nothing (rule 7)
  local c
  c=$(printf '%s' "$1" | tr '\t\r\n' '   ' | sed 's/^ *//; s/ *$//; s/  */ /g')
  case "$c" in ''|true|:|'exit 0'|echo|'echo '*|'test 1') return 0 ;; esac
  return 1
}

wait_quiet() { # wait_quiet <seconds>: until no dialog, no running turn and a box is drawn (the probe reads it next)
  local end=$((SECONDS + $1)) scr
  while [ $SECONDS -lt $end ]; do
    scr=$(screen_now)
    if ! has_dialog "$scr" && ! is_busy "$scr"; then
      box_text "$scr" >/dev/null && return 0
    fi
    be_sleep "$POLL"
  done
  return 1
}

shell_idle() { # shell_idle <tty> [screen]: only the tab's own shell is left on that tty, and (with a screen) it shows an empty prompt
  # The processes on the tty: exactly one shell (zsh, bash, ksh or sh) beside login, nothing else (an editor, ssh, a REPL,
  # a second shell). The screen: a last line that ends like an empty prompt ($ % # >).
  # A prompt of another shape is not proven empty: the caller leaves the tab open.
  local n
  n=$(be_procs | awk -v t="$1" '$2 == t { c = $3; k = split(c, p, "/"); c = p[k]; sub(/^-/, "", c)
      if (c == "login") next
      if (c == "zsh" || c == "bash" || c == "ksh" || c == "sh") { s++; next }
      o++ } END { print (o ? "other" : s + 0) }')
  [ "$n" = 1 ] || return 1
  [ $# -ge 2 ] || return 0
  # A box or a dialog still drawn above the prompt belongs to the session that has gone (no agent process is
  # left on the tty): only the last line counts.
  printf '%s\n' "$2" | nonblank | tail -n 1 | LC_ALL=C sed "s/$NBSP/ /g; s/[[:space:]]*\$//" | grep -q '[$%#>]$'
}

exit_shell() { # after the session's process is gone: leave the plain shell so the tab closes
  local scr n=0
  # the session's own helpers may take a moment to go, and a real terminal can draw the prompt seconds later
  while :; do
    scr=$(be_screen "$T_TTY" "$T_TAB" 2>/dev/null) || return 0
    shell_idle "$T_TTY" "$scr" && break
    [ $n -ge 10 ] && break
    be_sleep "$POLL"; n=$((n + 1))
  done
  if claude_on_tty "$T_TTY" || [ -n "$(tty_pids "$T_TTY" codex)" ] || ! shell_idle "$T_TTY" "$scr"; then
    note "something still runs in the tab on $T_TTY; the shell is left open"
    return 0
  fi
  be_type "$T_TTY" "$T_TAB" "exit" || return 0
  be_key "$T_TTY" "$T_TAB" cr || return 0
}

claude_on_tty() { # claude_on_tty <tty>: a claude process runs on that tty
  be_procs | awk -v t="$1" '$2 == t { n = split($3, p, "/"); if (p[n] == "claude") f = 1 } END { exit !f }'
}

EXIT_WORK=""   # the items of the last "Background work is running" dialog exit_work met

exit_work_items() { # exit_work_items <screen> -> the dialog's list of what stops with the session, one item a line
  printf '%s\n' "$1" | awk '/The following will stop when you exit/ { on = 1; next }
    on && /^[[:space:]]*([^[:alnum:][:space:]]+[[:space:]]*)?[0-9]+\.[[:space:]]/ { exit }
    on { sub(/^[[:space:]]+/, ""); sub(/[[:space:]]+$/, ""); if ($0 != "") print }'
}

exit_row() { # exit_row <screen> <label> -> the number of the dialog's row with that label
  printf '%s\n' "$1" | awk -v l="$2" '{ line = $0; if (!sub(/^[[:space:]]*([^[:alnum:][:space:]]+[[:space:]]*)?/, "", line)) next }
    line ~ /^[0-9]+\.[[:space:]]/ { n = line; sub(/\..*/, "", n); t = line; sub(/^[0-9]+\.[[:space:]]+/, "", t); sub(/[[:space:]]+$/, "", t)
      if (t == l) { print n; exit } }'
}

all_pass() { # all_pass <items> <regex>: every item matches; an empty or invalid regex (grep exit 2) lets nothing pass
  local i rc
  [ -n "$2" ] || return 1
  while IFS= read -r i; do
    [ -n "$i" ] || continue
    printf '%s\n' "$i" | grep -qE -- "$2" 2>/dev/null; rc=$?
    [ $rc = 0 ] || return 1
  done <<EOF
$1
EOF
  return 0
}

exit_work() { # exit_work <stop 0|1>: after /exit, Claude Code may ask what to do with background work it would stop
  # ("Background work is running": scheduled tasks, shells, monitors). Only the dialog this /exit opened is answered,
  # by the number of its labelled row: "Exit and stop tasks" when --stop-tasks was given or every item matches
  # term.close.pass_work (a passive artifact monitor by default), else "Stay". "Move to background" is never picked.
  # rc 0: no such dialog or the tasks are stopped; 3: kept (Stay), EXIT_WORK names the items; 5: the dialog stayed open
  local end=$((SECONDS + 10)) scr items pass row
  EXIT_WORK=""
  while :; do
    pid_alive_as "$T_PID" "$T_MATCH" || return 0
    scr=$(be_screen "$T_TTY" "$T_TAB" 2>/dev/null) || return 0
    printf '%s\n' "$scr" | grep -q 'Background work is running' && has_dialog "$scr" && break
    [ $SECONDS -ge $end ] && return 0
    be_sleep "$POLL"
  done
  items=$(exit_work_items "$scr"); EXIT_WORK=$(printf '%s' "$items" | paste -sd ';' - | sed 's/;/; /g')
  pass=$(cfg term.close.pass_work '^monitor · live updates for artifact')
  row=""
  if [ -n "$items" ] && { [ "$1" = 1 ] || all_pass "$items" "$pass"; }; then
    row=$(exit_row "$scr" "Exit and stop tasks")
  fi
  if [ -n "$row" ]; then
    be_type "$T_TTY" "$T_TAB" "$row" || return 5
    note "stopped with the session on $T_TTY: $EXIT_WORK"
    return 0
  fi
  row=$(exit_row "$scr" "Stay")
  if [ -n "$row" ]; then be_type "$T_TTY" "$T_TAB" "$row"; else be_key "$T_TTY" "$T_TAB" esc; fi
  settle
  has_dialog "$(be_screen "$T_TTY" "$T_TAB" 2>/dev/null)" && return 5
  return 3
}

exit_session() { # exit_session <exit word> <seconds> [stop 0|1]: type it, verify the PID is gone; never force; then its helpers (rule 18)
  local helpers rc=0
  helpers=$(session_helpers "$T_PID")
  submit "$1"
  [ "$1" = /exit ] && { exit_work "${3:-0}" || rc=$?; }
  case $rc in
    3) die 3 "background work holds the session on $T_TTY: ${EXIT_WORK:-unknown}; it stays (Stay picked). --stop-tasks ends it with the session" ;;
    5) die 5 "the background-work dialog on $T_TTY did not close; nothing more was typed" ;;
  esac
  wait_pid_gone "$T_PID" "$T_MATCH" "$2" ||
    die 5 "PID $T_PID is still alive after '$1'; nothing was force-closed, the tab is left as it is"
  stop_helpers "$helpers"
}

# ------------------------------------------------------------------ launching (rules 11 and 14)

local_cfg() { # local_cfg <key> [default]: from .local/config only (rule 14)
  local v
  v=$(cfg_read_file "$LOCAL_DIR/config" "$1") || v=${2:-}
  printf '%s\n' "$v"
}

launch_prefix() { # launch_prefix <role> -> "<command> [<profile flag> P] [--model M]"
  local cmd flag prof model line
  cmd=$(local_cfg launch.command claude)
  flag=$(local_cfg launch.profile_flag)
  prof=$(local_cfg "launch.profile.$1")
  model=$(local_cfg launch.model)
  printf '%s' "$cmd" | grep -Eq '^[A-Za-z0-9_./-]+$' ||
    die 3 "launch.command must be one command word, not '$cmd'"
  [ -z "$flag" ] || printf '%s' "$flag" | grep -Eq '^--?[A-Za-z0-9][A-Za-z0-9-]*$' ||
    die 3 "launch.profile_flag must be one flag such as -p, not '$flag'"
  if [ -n "$model" ] && ! printf '%s' "$model" | grep -Eq '^[a-z]+(\[1m\])?$'; then
    die 3 "launch.model must be an alias (opus, sonnet, ...), not '$model'"
  fi
  line=$cmd
  [ -n "$flag" ] && [ -n "$prof" ] && line="$line $flag $(shq "$prof")"
  [ -n "$model" ] && line="$line --model $(shq "$model")"
  printf '%s\n' "$line"
}

check_memory() {
  local min free
  min=$(cfg term.min_free_pct 20)
  case "$min" in ''|*[!0-9]*) die 3 "term.min_free_pct must be a whole number, not '$min'" ;; esac
  [ "$min" = 0 ] && return 0
  free=$(be_mem_free)
  case "$free" in ''|*[!0-9]*) die 3 "memory pressure cannot be read; not opening a tab (set term.min_free_pct=0 to skip the check)" ;; esac
  [ "$free" -lt "$min" ] && die 3 "memory pressure is high (${free}% free, minimum ${min}%); not opening a tab"
  return 0
}

count_live_workers() { # caller holds the lock
  local n=0 pid match
  while read -r pid match; do
    [ -n "$pid" ] || continue
    if [ "$pid" = null ] || pid_alive_as "$pid" "$match"; then n=$((n + 1)); fi
  done <<EOF
$(reg_read -r --argjson w "$((OPEN_WAIT + 60))" '.[] | select(.closed == null and .lost == null and (.role // "worker") == "worker")
  | if .pid == null then (if ((.opened | fromdateiso8601) > (now - $w)) then "null -" else empty end)
    else "\(.pid) \(.match)" end')
EOF
  echo "$n"
}

reserve() { # reserve <json entry> <role>: add the entry unless the worker cap is reached
  local cap n
  cap=$(cfg term.max_workers 4)
  reg_lock || die 3 "could not lock the registry"
  if [ "$2" = worker ]; then
    n=$(count_live_workers)
    if [ "$n" -ge "$cap" ]; then reg_unlock; die 3 "worker cap reached ($n of $cap open); not opening a tab"; fi
  fi
  reg_write --argjson e "$1" '. + [$e]' || { reg_unlock; die 3 "registry write failed"; }
  reg_unlock
}

find_pid() { # find_pid <tty> <match> <name> -> newest PID on that tty that runs <name> and whose command line holds <match>
  local end=$((SECONDS + OPEN_WAIT)) pid
  while :; do
    pid=$(be_procs | awk -v t="$1" -v m="$2" -v c="$3" '$2 == t && index($0, m) > 0 { n = split($3, p, "/"); if (p[n] == c) print $1 }' | sort -n | tail -1)
    [ -n "$pid" ] && { echo "$pid"; return 0; }
    [ $SECONDS -ge $end ] && return 1
    be_sleep "$POLL"
  done
}

login_shell() { # the shell a new tab runs its launch line in: $SHELL when it is zsh, bash, ksh or sh by an absolute path, else /bin/zsh
  local sh=${SHELL:-}
  printf '%s' "$sh" | grep -Eq '^/[A-Za-z0-9_./-]*/(zsh|bash|ksh|sh)$' || sh=/bin/zsh
  printf '%s\n' "$sh"
}

launch_command() { # launch_command <launch line> -> the command a new tab starts with
  # The login shell loads the user's environment (-l -i), runs the line and then becomes a plain login shell, so
  # the tab keeps a shell when the session ends. The line travels as hex: the terminal splits a tab's command
  # into words by its own quote and backslash rules, and no character of the line meets them (the command
  # itself holds no backslash and no single quote inside its one quoted word).
  local sh hex perl
  sh=$(login_shell)
  perl=$(command -v perl) && printf '%s' "$perl" | grep -Eq '^/[A-Za-z0-9_./-]+$' || { note "perl is required to open a tab"; return 1; }
  hex=$(printf '%s' "$1" | od -An -v -tx1 | tr -d ' \n')
  printf '%s' "$hex" | grep -Eq '^([0-9a-f][0-9a-f])+$' || { note "the launch line could not be encoded"; return 1; }
  printf "%s -lic 'eval \"\$(printf %%s %s | %s -e \"print pack(q(H*),<STDIN>)\")\"; exec %s -l'\n" "$sh" "$hex" "$perl" "$sh"
}

entry_place() { # entry_place <session id> -> the window key of its registry entry: its role's window, else its group
  local role g
  role=$(reg_read -r --arg s "$1" '[.[] | select(.session_id == $s)] | last | .role // ""')
  g=$(role_window "$role"); [ -n "$g" ] || g=$(reg_read -r --arg s "$1" '[.[] | select(.session_id == $s)] | last | .group // ""')
  printf '%s\n' "$g"
}
tag_entry() { # tag_entry <session id> <tty> <tab id>: tag the tab with its place so every home reads it; a failure is a note only
  local p n=0 lk
  # a session with no place of its own (no groups, no role window) is tagged "general": a grid tab knows its panes by it
  p=$(entry_place "$1"); [ -n "$p" ] || p=general
  # and with its layout, so a grid of another layout (a role's grid in a group's window) never takes its tab
  lk=$(entry_layout "$1")
  # a tab created a moment ago can be missing from iTerm2's list of sessions for some seconds: try again before a note
  until be_tag "$2" "$3" "$p" "$lk"; do
    n=$((n + 1)); [ "$n" -ge 6 ] && { note "tab $2 not tagged with its place '$p'"; return 0; }
    be_sleep "$POLL"
  done
}
close_signal_settings() { # " --settings '<json>'": the close-signal hooks for a Claude Code tab in any folder; empty when off
  # A session started outside the home does not read the home's .claude/settings.json; these hooks reach it anyway.
  local c
  [ "$(cfg term.close_on_read on)" = on ] || return 0
  c="$(shq "$TERM_SH_DIR/../hooks/close-signal")"
  printf ' --settings %s' "$(shq "$(jq -cn --arg c "$c" '{hooks: {
    PostToolUse: [{matcher: "AskUserQuestion", hooks: [{type: "command", command: $c}]}],
    UserPromptSubmit: [{hooks: [{type: "command", command: $c}]}],
    Stop: [{hooks: [{type: "command", command: $c}]}]}}')")"
}
launch_tab() { # launch_tab <sid> <command line> <match> [<window id>|new|current] [process name] [prompt word]: open, record tty/tab/window/pid, print the triple
  # <command line> is the command and its options; [prompt word] is the brief or message as one shell word
  # (built by the caller with shq), added last, after the name
  local sid=$1 out tab tty pid win name=${5:-} tabcmd line=$2
  [ -n "$name" ] || name=$(launch_name)
  # a Claude Code session starts with its name (see "Session names" in sessions.sh); a Codex one as recorded
  [ "$name" = codex ] || line=$(named_line "$line" "$sid")
  [ "$name" = codex ] || line="$line$(close_signal_settings)"
  [ -z "${6:-}" ] || line="$line $6"
  tabcmd=$(launch_command "$line") || { reg_set "$sid" '{closed: $c}' --arg c "$(now_utc)"; die 3 "no tab was opened"; }
  out=$(be_open "$tabcmd" "${4:-current}") || { reg_set "$sid" '{closed: $c}' --arg c "$(now_utc)"; die 4 "could not open a tab"; }
  read -r tab tty win <<EOF
$out
EOF
  # a tab that opened is always named on stdout ("<sid> <tty> -"), also when the registry cannot record it
  reg_set "$sid" '{tab: $tab, tty: $tty, window: (if $w == "" then null else $w end)}' --arg tab "$tab" --arg tty "$tty" --arg w "${win:-}" ||
    { echo "$sid $tty -"; die 3 "tab $tty opened but the registry could not be updated; close it by hand"; }
  tag_entry "$sid" "$tty" "$tab"
  # a new window for a grid: the default window size leaves tiny panes, so it takes the screen
  if [ "${4:-}" = new ] && [ -n "${win:-}" ] && grid_entry "$sid"; then be_fit_window "$win" || note "window $win keeps its size"; fi
  pid=$(find_pid "$tty" "$3" "$name") || {
    reg_set "$sid" '{closed: $c}' --arg c "$(now_utc)"
    die 5 "tab $tty opened but no process matching the launch appeared; marked closed"
  }
  reg_set "$sid" '{pid: ($p | tonumber)}' --arg p "$pid" ||
    { echo "$sid $tty $pid"; die 3 "tab $tty (PID $pid) opened but the registry could not be updated"; }
  name_tab "$sid" "$tty" "$tab"
  # a tab that just became a grid loses a title it got while it held one session: each pane shows its own name
  case "${4:-}" in split:*) names_on && be_layout untitle "$tty" >/dev/null 2>&1 ;; esac
  # reopen and thaw launch in order and sort each window once at the end (ORDER_AT_END=1)
  tmux_pane "$tab" >/dev/null || [ "${ORDER_AT_END:-0}" = 1 ] || order_window "$tty"
  echo "$sid $tty $pid"
}

record_profile() { # record_profile <sid> <pid> <role> <dir>: the resume line names the profile the session really runs under
  # Only with a profile flag and no launch.profile.<role>: the machine picked the profile itself, and the session
  # file of the new process says which (as for an adopted tab). No file in time, another id or no profile: the
  # line stays as recorded, without a profile.
  local sf="" end line s_sid prof
  [ -n "$(local_cfg launch.profile_flag)" ] && [ -z "$(local_cfg "launch.profile.$3")" ] || return 0
  end=$((SECONDS + OPEN_WAIT))
  until sf=$(session_of_pid "$2"); do
    [ $SECONDS -ge $end ] && { note "no session file for PID $2 yet; the resume line is recorded without a profile"; return 0; }
    be_sleep "$POLL"
  done
  s_sid=$(printf '%s' "$sf" | cut -d"$US" -f1); prof=$(printf '%s' "$sf" | cut -d"$US" -f5)
  [ "$s_sid" = "$1" ] && [ -n "$prof" ] || return 0
  line=$(resume_line "$4" "" "$prof" "$1") || return 0
  reg_set "$1" '{resume: $r}' --arg r "$line" || note "registry not updated with the profile of $1"
}

# ------------------------------------------------------------------ verbs

cmd_open() {
  local dir="" issue="" role=worker brief="" brief_file="" sid prefix line resume match entry group="" gfrom win=current out
  local name="" place="" prompt tmux=0 tty
  [ $# -ge 1 ] || die 2 "usage: open <dir> [--issue N] [--role worker|orchestrator] [--group G] [--name T] [--tmux] [--brief T|--brief-file F]"
  dir=$1; shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --issue) issue=${2:-}; shift 2 ;;
      --role) role=${2:-}; shift 2 ;;
      --group) group=${2:-}; [ -n "$group" ] || die 2 "--group needs a group name"; shift 2 ;;
      --name) name=${2:-}; [ -n "$name" ] || die 2 "--name needs a text"; shift 2 ;;
      --brief) brief=${2:-}; shift 2 ;;
      --brief-file) brief_file=${2:-}; shift 2 ;;
      --tmux) tmux=1; shift ;;
      *) die 2 "open: unknown option '$1'" ;;
    esac
  done
  need_helpers claude
  case "$role" in worker|orchestrator) ;; *) die 2 "role must be worker or orchestrator" ;; esac
  case "$issue" in *[!0-9]*) die 2 "issue must be a number" ;; esac
  case "$brief" in *"
"*) die 2 "the brief must be one line; use --brief-file for more" ;; esac
  case "$name" in *"
"*) die 2 "the name must be one line" ;; esac
  [ -z "$brief_file" ] || [ -f "$brief_file" ] || die 2 "no brief file '$brief_file'"
  dir=$(cd "$dir" 2>/dev/null && pwd -P) || die 2 "no such directory"
  if [ -n "$group" ]; then
    group_known "$group" || die 2 "unknown group '$group' (term.groups in .local/config: $(groups_list | tr '\n' ' '))"
  fi
  prefix=$(launch_prefix "$role") || exit $?
  check_memory
  if [ -n "$group" ] || [ -n "$(local_cfg term.groups)" ]; then
    gfrom=explicit
    if [ -z "$group" ]; then read -r group gfrom <<EOF
$(group_of_cwd "$dir")
EOF
      [ "$gfrom" = fallback ] && out=$(classify_dir "$dir") && { group=$out; gfrom=classify; }
    fi
    place=$group
  fi
  # a role with a window of its own goes there; its group stays as found above
  out=$(role_window "$role"); [ -n "$out" ] && place=$out
  if [ "$tmux" = 1 ]; then   # a detached tmux session, named after the home and the issue; no window is placed
    win="tmux:$(be_tmux_name "$(tmux_base "$issue")")" || die 3 "no free tmux session name"
    place=""
  else   # its place's window; a pane of its grid when the layout is a grid (see "Layout" in sessions.sh)
    win=$(layout_target "$place" "$role" "$group" "$(survey_json)")
  fi
  out=""
  sid=$(be_uuid)
  resume="cd $(shq "$dir") && $prefix --resume $sid"
  line="cd $(shq "$dir") && $prefix --session-id $sid"
  prompt=""
  [ -n "$brief" ] && prompt=$(shq "$brief")
  [ -n "$brief_file" ] && prompt="\"\$(cat $(shq "$(cd "$(dirname "$brief_file")" && pwd -P)/$(basename "$brief_file")"))\""
  match=$sid
  entry=$(jq -nc --arg sid "$sid" --arg cwd "$dir" --arg issue "$issue" --arg resume "$resume" \
    --arg opened "$(now_utc)" --arg role "$role" --arg match "$match" --arg group "$group" --arg gfrom "${gfrom:-}" --arg name "$name" \
    '{session_id: $sid, tty: null, pid: null, cwd: $cwd, issue: (if $issue == "" then null else ($issue | tonumber) end),
      resume: $resume, opened: $opened, closed: null, role: $role, tab: null, match: $match,
      group: (if $group == "" then null else $group end), group_from: (if $gfrom == "" then null else $gfrom end)}
      + (if $name == "" then {} else {name: $name} end)')
  reserve "$entry" "$role"
  out=$(launch_tab "$sid" "$line" "$match" "$win" "" "$prompt") || exit $?
  record_profile "$sid" "${out##* }" "$role" "$dir"
  [ -n "$place" ] && [ "$win" = new ] && { cache_window "$place" "$(reg_read -r --arg s "$sid" '.[] | select(.session_id == $s) | .window // empty')" || note "window not cached"; }
  # term.role.<role>.first=on: the tab becomes the first tab of its window (needs the mover; else it stays last)
  if [ "$(local_cfg "term.role.$role.first")" = on ] && [ "$tmux" = 0 ] && [ -n "$place" ] && case "$win" in split:*) false ;; *) true ;; esac; then
    tty=$(printf '%s' "$out" | awk '{ print $2 }')
    be_move "$tty" "$tty" first >/dev/null 2>&1 || note "tab $tty stays last in its window (no mover: term.iterm_python)"
  fi
  echo "$out"
}

classify_dir() { # classify_dir <dir> -> a configured group from the command term.classify names, for a folder no group's folders cover
  # The command gets the folder and the groups (comma-separated) and prints one group name; anything else,
  # a failure or no answer in TERM_SH_CLASSIFY_WAIT seconds (default 20) keeps the general fallback.
  local cmd out f
  cmd=$(local_cfg term.classify); case "$cmd" in "~/"*) cmd="$HOME/${cmd#"~/"}" ;; esac
  [ -n "$cmd" ] || return 1
  [ -x "$cmd" ] || { note "term.classify: '$cmd' is not an executable; the folder stays in general"; return 1; }
  # the answer goes to a file, not a pipe: a child the command left running cannot hold open past the time limit
  f=$(mktemp "$LOCAL_DIR/classify.XXXXXX") || return 1
  # only an answer of a command that ended well counts (a failure or the time limit keeps general)
  perl -e 'alarm shift; exec @ARGV' "${TERM_SH_CLASSIFY_WAIT:-20}" "$cmd" "$1" "$(groups_list | paste -sd, -)" > "$f" 2>/dev/null < /dev/null ||
    { rm -f "$f"; return 1; }
  out=$(head -1 "$f" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'); rm -f "$f"
  [ -n "$out" ] && [ "$out" != general ] && group_known "$out" || return 1
  printf '%s\n' "$out"
}

whole_number() { # whole_number <value> <option>: a plain number of 1 to 6 digits, else exit 2 (it reaches shell arithmetic)
  printf '%s' "$1" | grep -Eq '^[0-9]{1,6}$' || die 2 "$2 must be a whole number, not '$1'"
}

tmux_again() { # tmux_again <session id> -> "tmux:<free name>" when the session last ran in a tmux pane; rc 1 otherwise
  # (resume, thaw and reopen bring such a session back into tmux, never into a terminal window)
  local w
  w=$(reg_read -r --arg s "$1" '[.[] | select(.session_id == $s)] | last | .window // empty')
  case "$w" in tmux:*) ;; *) return 1 ;; esac
  printf 'tmux:%s\n' "$(be_tmux_name "$(tmux_base "$(reg_read -r --arg s "$1" '[.[] | select(.session_id == $s)] | last | .issue // empty')")")"
}

tmux_base() { # tmux_base <issue> -> "<home folder>-<issue>" (or "-worker"), letters, digits, - and _ only
  printf '%s-%s\n' "$(basename "$HOME_ROOT")" "${1:-worker}" | LC_ALL=C tr -c 'A-Za-z0-9_\n-' '-'
}

cmd_screen() {
  local target lines=0 scr
  [ $# -ge 1 ] || die 2 "usage: screen <target> [--lines N]"
  target=$1; shift
  [ "${1:-}" = --lines ] && lines=${2:-0}
  need_helpers; resolve "$target"
  scr=$(screen_now | sed -e :a -e '/^[[:space:]]*$/{$d;N;ba' -e '}')
  if [ "$lines" -gt 0 ] 2>/dev/null; then printf '%s\n' "$scr" | tail -n "$lines"; else printf '%s\n' "$scr"; fi
}

state_of() { # state_of <screen>
  local b n
  if has_dialog "$1"; then echo dialog; return; fi
  if is_busy "$1"; then echo busy; return; fi
  b=$(box_text "$1") || { echo shell; return; }
  n=$(bg_count "$1")
  if [ -n "$n" ] && [ "$n" -gt 0 ]; then echo bg; return; fi
  if [ -n "$b" ]; then echo text; else echo idle; fi   # never "draft": only the probe proves one
}

cmd_state() {
  [ $# -ge 1 ] || die 2 "usage: state <target>"
  need_helpers; resolve "$1"
  if [ -n "$T_PID" ] && [ "$T_ALIVE" = 0 ]; then echo gone; return 0; fi
  local st
  st=$(state_of "$(screen_now)")
  echo "$st"
  # text in the box: a suggestion or an unsent draft; state types nothing, so it cannot tell which.
  # Exit 3 so that "state && close" never runs past it; "term.sh probe" tells the two apart
  if [ "$st" = text ]; then
    note "text in the box on $T_TTY is unproven (a suggestion or a draft); run 'term.sh probe $T_TTY' before asking, refusing or erasing anything"
    exit 3
  fi
  return 0
}

cmd_probe() { # probe <target>: type one marker into the box and read it back -> "box=empty|suggestion|draft|unsure"
  [ $# -eq 1 ] || die 2 "usage: probe <target>"
  need_helpers; resolve "$1"
  not_caller
  [ "$T_REG" = 1 ] || { echo box=unsure; die 3 "probe works only on tabs this home opened or adopted (none recorded on $T_TTY)"; }
  [ "$T_ALIVE" = 1 ] || { echo box=unsure; die 4 "session $T_SID is not running"; }
  if box_probe probe; then echo "box=$PROBE_BOX"; return 0; fi
  echo "box=$PROBE_BOX"
  [ "$PROBE_BOX" = draft ] && printf 'draft: %s\n' "$(printf '%s' "$PROBE_TEXT" | tr '\n' ' ' | cut -c1-300)" >&2
  [ -n "$PROBE_FILE" ] && note "the text is saved in $PROBE_FILE"
  exit 3
}

cmd_send() {
  local target text after="" after_set=0 timeout=600 end scr b row draft=$'\001' after_ok=0
  [ $# -ge 2 ] || die 2 "usage: send <target> <text> [--after CMD] [--timeout S] | send <target> --relay WORDS | send <target> --cancel-dialog"
  target=$1; shift
  case "$1" in
    --relay)
      [ $# -eq 2 ] || die 2 "usage: send <target> --relay \"<the owner's own words>\" (no other option)"
      send_relay "$target" "$2"; return ;;
    --cancel-dialog)
      [ $# -eq 1 ] || die 2 "usage: send <target> --cancel-dialog (no other option)"
      send_cancel "$target"; return ;;
  esac
  text=$1; shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --after) after=${2:-}; after_set=1; shift 2 ;;
      --timeout) timeout=${2:-}; whole_number "$timeout" --timeout; shift 2 ;;
      *) die 2 "send: unknown option '$1'" ;;
    esac
  done
  one_line "$text"
  if [ "$after_set" = 1 ] && trivial_check "$after"; then
    die 3 "--after '$after' proves nothing; the check must prove the login, e.g. a CLI identity call"
  fi
  need_helpers; resolve "$target"
  [ -z "$after" ] && after_ok=1
  end=$((SECONDS + timeout))
  while [ $SECONDS -lt $end ]; do
    if [ "$after_ok" = 0 ]; then
      if /bin/bash -c "$after" >/dev/null 2>&1; then after_ok=1; else be_sleep "$POLL"; continue; fi
    fi
    scr=$(screen_now)   # read after the check, never before it
    if has_dialog "$scr"; then
      if [ -n "$after" ] && row=$(login_row "$scr") && answer_freetext login_row "$row" "$text"; then
        echo "ANSWERED $T_TTY (login dialog, free-text row $row, after the check passed)"
        return 0
      fi
      be_sleep "$POLL"; continue
    fi
    if is_busy "$scr"; then be_sleep "$POLL"; continue; fi
    if ! b=$(box_text "$scr"); then be_sleep "$POLL"; continue; fi
    if [ "$b" != "$draft" ]; then   # one probe per box content: an empty box is probed too
      if box_probe send; then
        submit "$text"
        if [ "$PROBE_BOX" = suggestion ]; then echo "SENT $T_TTY (cleared a suggestion)"; else echo "SENT $T_TTY"; fi
        return 0
      fi
      draft=$b
      if [ "$PROBE_BOX" = draft ]; then note "a real draft is in the box on $T_TTY; waiting, it is never cleared"
      else note "the box on $T_TTY could not be proven empty; waiting until it changes"; fi
    fi
    be_sleep "$POLL"
  done
  die 5 "timed out on $T_TTY; nothing was sent"
}

one_line() { # one_line <text>: refuse empty or multi-line text
  [ -n "$1" ] || die 2 "empty text"
  case "$1" in *"
"*|*$'\r'*) die 2 "text must be one line (put long content in a file and send its path)" ;; esac
}

send_relay() { # send_relay <target> <words>: the owner's own words into an open dialog's free-text row (rule 16)
  local scr row
  one_line "$2"
  need_helpers; resolve "$1"
  scr=$(screen_now)
  has_dialog "$scr" || die 3 "no dialog is open on $T_TTY; nothing relayed"
  is_checkbox_dialog "$scr" && die 3 "the dialog on $T_TTY is a checkbox dialog; only the owner answers it, in that tab; nothing relayed"
  row=$(freetext_row "$scr") || die 3 "the dialog on $T_TTY has no free-text row; nothing relayed (a listed option is never picked)"
  answer_freetext dialog_row "$row" "$2" || die 3 "the free-text row of the dialog on $T_TTY changed; nothing relayed"
  echo "RELAYED $T_TTY (free-text row $row)"
}

send_cancel() { # send_cancel <target>: one Esc on an open dialog, then check it closed (rule 17)
  need_helpers; resolve "$1"
  has_dialog "$(screen_now)" || die 3 "no dialog is open on $T_TTY; nothing pressed"
  be_key "$T_TTY" "$T_TAB" esc || die 4 "tab on $T_TTY is gone"
  settle
  has_dialog "$(screen_now)" && die 5 "the dialog on $T_TTY is still open after one Esc; not pressed again"
  echo "CANCELLED $T_TTY"
}

issue_state() { # issue_state <repo> <n> [run id] -> final | no-final | other-final | owner-label | unreadable-comments | unreadable-labels (rule 8; read only)
  # With a run id only that run's final comment counts: another run's final alone is other-final.
  local raw comments labels
  raw=$(gh api --paginate "repos/$1/issues/$2/comments?per_page=100" 2>/dev/null) &&
    comments=$(printf '%s' "$raw" | jq -s 'add // []' 2>/dev/null) || { echo unreadable-comments; return 0; }
  if ! printf '%s' "$comments" | jq -e --arg r "${3:-}" 'any(.[]; .body | if $r == "" then test("^<!-- home-log run=[^ ]+ state=final -->")
      else startswith("<!-- home-log run=" + $r + " state=final -->") end)' >/dev/null; then
    [ -n "${3:-}" ] && printf '%s' "$comments" | jq -e 'any(.[]; .body | test("^<!-- home-log run=[^ ]+ state=final -->"))' >/dev/null &&
      { echo other-final; return 0; }
    echo no-final; return 0
  fi
  labels=$(gh api "repos/$1/issues/$2" --jq '.labels[].name' 2>/dev/null) || { echo unreadable-labels; return 0; }
  printf '%s\n' "$labels" | grep -qxF -- "$(cfg labels.needs_owner needs-owner)" && { echo owner-label; return 0; }
  echo final
}

issue_finished() { # issue_finished <repo> <n> [run id]: a final home-log comment (of that run) exists and no owner label (rule 8)
  local repo=$1 n=$2
  case "$(issue_state "$repo" "$n" "${3:-}")" in
    final) return 0 ;;
    unreadable-comments) die 3 "cannot read the comments of $repo#$n; not closing" ;;
    no-final) die 3 "issue $repo#$n has no final home-log comment; not closing" ;;
    other-final) die 3 "the final home-log comment on $repo#$n is of another run, not of this session ($3); not closing" ;;
    owner-label) die 3 "issue $repo#$n carries '$(cfg labels.needs_owner needs-owner)' (a question waits on the owner); not closing" ;;
    *) die 3 "cannot read the labels of $repo#$n; not closing" ;;
  esac
}

pick_issue() { # pick_issue <given>: the registry issue unless the caller passed a different one
  if [ -n "$1" ] && [ -n "$T_ISSUE" ] && [ "$1" != "$T_ISSUE" ]; then
    die 3 "session $T_SID belongs to issue #$T_ISSUE, not #$1"
  fi
  if [ -n "$1" ]; then echo "$1"; else echo "$T_ISSUE"; fi
}

has_resume() { # the session can be reopened: a resume line was built at adopt, or recorded at open or adopt
  if [ "$ADOPT_NEW" = 1 ]; then [ -n "$ADOPT_RESUME" ]; return; fi
  [ "$T_MATCH" = "$T_SID" ] && [ "$T_ADOPTED" = 0 ] && return 0
  [ -n "$(reg_read -r --arg s "$T_SID" '.[] | select(.session_id == $s) | .resume // empty')" ]
}

CODEX_EXIT=/quit   # the line that ends a Codex session; the real-tab check of Codex tabs confirms or corrects it

exit_word() { # the line that ends the session: /exit for Claude Code, CODEX_EXIT for Codex, exit for a plain command
  if [ "$T_KIND" = codex ]; then echo "$CODEX_EXIT"
  elif [ "$T_MATCH" = "$T_SID" ] || [ "$T_ADOPTED" = 1 ] || [ -n "$T_MOVED" ]; then echo /exit; else echo exit; fi
}

codex_same_thread() { # a Codex tab is acted on only while its record still names the recorded thread
  local ct
  [ "$T_KIND" = codex ] || return 0
  ct=$(codex_thread "$T_TTY" "$T_PID") && [ "${ct%%"$US"*}" = "$T_SID" ] ||
    die 3 "the Codex tab on $T_TTY no longer matches its thread record; it is listed only and nothing is typed"
}

not_caller() { # after resolve: refuse the session that runs this call (an orchestrator never closes or parks itself)
  find_caller
  if is_caller "$T_TTY" || { [ -n "$T_SID" ] && { [ "$T_SID" = "${CLAUDE_CODE_SESSION_ID:-}" ] || [ "$T_SID" = "${CODEX_THREAD_ID:-}" ]; }; }; then
    die 3 "the tab on $T_TTY runs the session that called this; it never closes or parks itself"
  fi
  return 0
}

cmd_close() {
  local target issue="" repo=$HOME_REPO timeout=$EXIT_WAIT scr n adopt=0 word box=none stop=0
  [ $# -ge 1 ] || die 2 "usage: close <target> [--issue N] [--adopt] [--repo OWNER/REPO] [--timeout S] [--stop-tasks]"
  target=$1; shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --issue) issue=${2:-}; shift 2 ;;
      --adopt) adopt=1; shift ;;
      --repo) repo=${2:-}; shift 2 ;;
      --timeout) timeout=${2:-}; whole_number "$timeout" --timeout; shift 2 ;;
      --stop-tasks) stop=1; shift ;;
      *) die 2 "close: unknown option '$1'" ;;
    esac
  done
  case "$issue" in *[!0-9]*) die 2 "issue must be a number" ;; esac
  printf '%s' "$repo" | grep -Eq '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' ||
    die 2 "close needs the repo as OWNER/REPO (--repo, or repo in home.config)"
  need_helpers; resolve "$target"
  not_caller
  [ "$adopt" = 1 ] && adopt_target "$target"
  [ "$T_REG" = 1 ] || [ "$ADOPT_NEW" = 1 ] ||
    die 3 "close works only on tabs this home opened (none recorded on $T_TTY; the owner's own tab needs --adopt)"
  [ "$T_REG" = 0 ] || [ -n "$T_PID" ] ||
    die 3 "the session on $T_TTY is still starting (no process is recorded for it yet); not closing"
  [ "$T_ADOPTED" = 0 ] || [ "$adopt" = 1 ] ||
    die 3 "the tab on $T_TTY is the owner's own (recorded with --adopt); close it only when the owner named it, with --adopt"
  issue=$(pick_issue "$issue") || exit $?
  if [ -n "$issue" ]; then
    # a worker tab this home opened: only the final comment of its own run counts. The owner's own tab and an
    # orchestrator tab (it hands its issue to workers, so another run writes the final): a final of any run
    if [ "$T_ADOPTED" = 1 ] || [ "$T_ROLE" = orchestrator ]; then issue_finished "$repo" "$issue"; else issue_finished "$repo" "$issue" "$(run_id)"; fi
  elif [ "$adopt" = 0 ] || [ "$T_ADOPTED" = 0 ]; then
    die 2 "close needs the issue number (--issue N, or one recorded at open)"
  fi
  if [ "$T_ALIVE" = 1 ]; then
    codex_same_thread
    word=$(exit_word) || exit $?
    scr=$(screen_now)
    has_dialog "$scr" && die 3 "a question is open on $T_TTY; not closing"
    is_busy "$scr" && die 3 "a turn is running on $T_TTY; not closing"
    n=$(bg_count "$scr")
    # a Claude Code that counts "background tasks" lists them in a dialog at /exit, and exit_work decides there
    if [ -n "$n" ] && [ "$n" -gt 0 ] && { [ "$word" != /exit ] || ! bg_listed "$scr"; }; then
      die 3 "$n background job(s) on $T_TTY; not closing"
    fi
    if [ "$word" != exit ]; then
      box_text "$scr" >/dev/null || die 3 "no input box on $T_TTY; not closing"
      close_with_draft >/dev/null
      adopt_record   # recorded before the first key (rule 15)
      box_probe close || draft_refuse "not closing"
      box=$PROBE_BOX
    fi
    adopt_record
    exit_session "$word" "$timeout" "$stop"
  else   # the session ended before this call: what was typed or started in that tab since is unknown
    shell_idle "$T_TTY" "$(screen_now)" ||
      die 3 "the session on $T_TTY is gone, but its tab is not a lone shell at an empty prompt (another program runs there or text is typed); not closing"
  fi
  bind_issue "$issue"   # set only now: the finished-issue check passed and the session exited
  exit_shell
  reg_set "$T_SID" '{closed: $c, box: $b}' --arg c "$(now_utc)" --arg b "$box" || note "registry not updated"
  echo "CLOSED $T_SID $T_TTY box=$box"
}

cmd_park() {
  local target issue="" timeout=$EXIT_WAIT scr q="" qa text dialog=0 adopt=0 word box=dialog
  [ $# -ge 1 ] || die 2 "usage: park <target> [--issue N] [--adopt] [--timeout S]"
  target=$1; shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --issue) issue=${2:-}; shift 2 ;;
      --adopt) adopt=1; shift ;;
      --timeout) timeout=${2:-}; whole_number "$timeout" --timeout; shift 2 ;;
      *) die 2 "park: unknown option '$1'" ;;
    esac
  done
  case "$issue" in *[!0-9]*) die 2 "issue must be a number" ;; esac
  need_helpers; resolve "$target"
  not_caller
  [ "$adopt" = 1 ] && adopt_target "$target"
  [ "$T_REG" = 1 ] || [ "$ADOPT_NEW" = 1 ] || die 3 "park works only on tabs this home opened (the owner's own tab needs --adopt)"
  [ "$T_ADOPTED" = 0 ] || [ "$adopt" = 1 ] ||
    die 3 "the tab on $T_TTY is the owner's own (recorded with --adopt); park it only when the owner named it, with --adopt"
  has_resume || die 3 "park needs a session whose id is known (launched with one, or named in its session file)"
  [ "$T_ALIVE" = 1 ] || die 4 "session $T_SID is not running"
  follow_live
  issue=$(pick_issue "$issue") || exit $?
  [ -n "$issue" ] || die 2 "park needs the issue number"
  codex_same_thread
  word=$(exit_word) || exit $?
  if [ "$adopt" = 1 ]; then
    run_has_comment "$HOME_REPO" "$issue" "$(run_id)"
    case $? in
      0) ;;
      2) die 3 "cannot read the comments of issue #$issue; nothing was recorded" ;;
      *) die 3 "run 'scripts/home-log start $issue --run-id $(run_id)' first; nothing was recorded" ;;
    esac
  fi
  scr=$(screen_now)
  if has_dialog "$scr"; then
    [ "$T_KIND" = codex ] && die 3 "a dialog is open on the Codex tab $T_TTY; not parking (Esc could answer it)"
    dialog=1
    q=$(dialog_question "$scr") || q="(open question on screen; see the session)"
  else
    is_busy "$scr" && die 3 "session is busy; park it when idle"
    box_text "$scr" >/dev/null || die 3 "no input box on $T_TTY; not parking"
    close_with_draft >/dev/null
    adopt_record   # recorded before the first key (rule 15)
    box_probe park || draft_refuse "not parking"
    box=$PROBE_BOX
  fi
  adopt_record
  text="Parked by term.sh. Input box: $box. Resume: $(reg_read -r --arg s "$T_SID" '.[] | select(.session_id == $s) | .resume')"
  qa=(); [ -n "$q" ] && qa=(--question "$q")
  "$HOME_LOG" checkpoint "$issue" --run-id "$(run_id)" --park ${qa[@]+"${qa[@]}"} --text "$text" >/dev/null ||
    die 3 "home-log failed; the session is left running"
  bind_issue "$issue"
  if [ "$dialog" = 1 ]; then
    be_key "$T_TTY" "$T_TAB" esc; settle   # Esc cancels the dialog; it never answers it
    wait_quiet "$timeout" || die 5 "the session on $T_TTY did not settle after the dialog was cancelled"
    # the box under the dialog is probed like any other: a draft there keeps the session (the issue already
    # holds the park checkpoint; it is resumed or closed from there)
    box_probe park || draft_refuse "not parking; the dialog was cancelled and the session is left running"
    box="dialog+$PROBE_BOX"
    reg_set "$T_SID" '{box: $b}' --arg b "$box" || note "registry not updated"
  fi
  exit_session "$word" "$timeout"
  exit_shell
  reg_set "$T_SID" '{closed: $c, parked: true, box: $b}' --arg c "$(now_utc)" --arg b "$box" || note "registry not updated"
  echo "PARKED $T_SID issue #$issue box=$box"
}

F_VERDICT=""; F_REPO=""

finished_verdict() { # finished_verdict <registry entry json> <live tabs>: sets F_VERDICT and F_REPO; reads only
  # The checks of close, in its order: the tab and the process, the issue, the screen. keep:<reason> = close
  # would refuse and the reason is known; unsure:<what> = it could not be read here (close decides itself).
  local e=$1 tty tab sid pid match issue role kind cwd run adopted live alive=0 scr n b ct sf
  F_VERDICT=""; F_REPO=""
  IFS=$US read -r tty tab sid pid match issue role kind cwd run adopted <<EOF
$(printf '%s' "$e" | jq -r '[.tty, (.tab // ""), .session_id, (.pid // "" | tostring), (.match // ""), (.issue // "" | tostring),
    (.role // "worker"), (.kind // "claude"), (.cwd // ""), (.moved_from // .session_id), (if .adopted == true then "1" else "0" end)] | join("\u001f")')
EOF
  live=$(printf '%s\n' "$2" | awk -v t="$tty" '$2 == t && !f { print $1; f = 1 }')
  if [ -z "$live" ] || { [ -n "$tab" ] && [ "$live" != "$tab" ]; }; then F_VERDICT=keep:tab-gone; return 0; fi
  if is_caller "$tty" || [ "$sid" = "${CLAUDE_CODE_SESSION_ID:-}" ] || [ "$sid" = "${CODEX_THREAD_ID:-}" ]; then F_VERDICT=keep:caller; return 0; fi
  [ "$adopted" = 0 ] || { F_VERDICT=keep:owner-tab; return 0; }   # the owner's own tab (every Codex tab is one): closed only on the owner's word, with --adopt
  if [ -n "$pid" ] && be_pid_cmd "$pid" >/dev/null; then
    { [ "$(be_pid_tty "$pid")" = "$tty" ] && pid_alive_as "$pid" "$match"; } || { F_VERDICT=unsure:process; return 0; }
    alive=1
  fi
  [ -n "$pid" ] || { F_VERDICT=keep:starting; return 0; }   # the tab exists and no process is recorded yet: the launch is not over
  # The session moved to another id (as after /clear or /resume): the tab may hold other work than its issue's run.
  [ "$run" = "$sid" ] || { F_VERDICT=keep:moved; return 0; }
  if [ "$alive" = 1 ] && [ "$kind" = claude ] && sf=$(session_of_pid "$pid"); then
    sf=${sf%%"$US"*}
    is_uuid "$sf" && [ "$sf" != "$sid" ] && { F_VERDICT=keep:moved; return 0; }
  fi
  [ -n "$issue" ] || { F_VERDICT=keep:no-issue; return 0; }
  F_REPO=$HOME_REPO   # an orchestrator tab was opened for an issue of the home it runs in
  if [ "$role" = orchestrator ]; then F_REPO=$(cfg_read_file "$cwd/home.config" repo) || F_REPO=""; fi
  printf '%s' "$F_REPO" | grep -Eq '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' || { F_REPO=""; F_VERDICT=unsure:issue-repo; return 0; }
  case "$(issue_state "$F_REPO" "$issue" "$run")" in
    final) ;;
    no-final) F_VERDICT=keep:no-final; return 0 ;;
    other-final) if [ "$role" = orchestrator ]; then F_VERDICT=unsure:other-run; else F_VERDICT=keep:other-run; fi; return 0 ;;
    owner-label) F_VERDICT=keep:owner-question; return 0 ;;
    *) F_VERDICT=unsure:issue-unreadable; return 0 ;;
  esac
  if [ "$alive" = 0 ]; then   # the session ended on its own; close ends the shell, only a lone shell at an empty prompt
    scr=$(be_screen "$tty" "$live" 2>/dev/null) || { F_VERDICT=unsure:screen; return 0; }
    if shell_idle "$tty" "$scr"; then F_VERDICT=closable; else F_VERDICT=keep:shell; fi
    return 0
  fi
  if [ "$kind" = codex ]; then
    ct=$(codex_thread "$tty" "$pid") && [ "${ct%%"$US"*}" = "$sid" ] || { F_VERDICT=keep:codex-no-thread; return 0; }
  fi
  scr=$(be_screen "$tty" "$live" 2>/dev/null) || { F_VERDICT=unsure:screen; return 0; }
  has_dialog "$scr" && { F_VERDICT=keep:dialog; return 0; }
  is_busy "$scr" && { F_VERDICT=keep:busy; return 0; }
  n=$(bg_count "$scr")
  [ -n "$n" ] && [ "$n" -gt 0 ] && { F_VERDICT=keep:background; return 0; }
  b=$(box_text "$scr") || { F_VERDICT=unsure:no-box; return 0; }
  [ -z "$b" ] || { F_VERDICT=unsure:box; return 0; }   # a suggestion or a draft: only the probe of close can tell
  F_VERDICT=closable
}

cmd_autoclose() { # autoclose <session id> --tty T --pid P [--read-at S]: the one-shot closer the close-signal hook starts
  # It runs detached, outside every session, after the owner's read answer ended a turn. It proves the tab still
  # runs that session, waits for the screen to settle, then runs close itself (every check, the box probe); a
  # registered worker tab as close does it, any other tab (the owner's own, a Codex tab) with --adopt: the read
  # answer typed in that very tab is the owner's word on it (term.close_on_read.owner_tabs, default on).
  local sid tty="" pid="" ra="" fin repo issue lockd grace kind=claude reg sf ct out rc=1 i=0 args ccwd="" clast="" cands p t ctitle scr again=0
  [ $# -ge 1 ] || die 2 "usage: autoclose <session id> --tty T --pid P | --codex-cwd DIR --codex-last TEXT [--read-at S]"
  sid=$1; shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --tty) tty=${2:-}; shift 2 ;;
      --pid) pid=${2:-}; shift 2 ;;
      --read-at) ra=${2:-}; shift 2 ;;
      --codex-cwd) ccwd=${2:-}; shift 2 ;;
      --codex-last) clast=${2:-}; shift 2 ;;
      *) die 2 "autoclose: unknown option '$1'" ;;
    esac
  done
  is_uuid "$sid" || die 2 "autoclose needs a session id"
  if [ -z "$ccwd" ]; then
    printf '%s' "$tty" | grep -Eq '^[A-Za-z0-9]+$' || die 2 "autoclose needs --tty <tty>"
    case "$pid" in ''|*[!0-9]*) die 2 "autoclose needs --pid N" ;; esac
  else
    [ -n "$clast" ] || die 2 "autoclose --codex-cwd needs --codex-last"
  fi
  case "$ra" in ''|*[!0-9]*) ra=$(date +%s) ;; esac
  need_helpers; find_caller
  [ "$IN_SESSION" = 0 ] || die 3 "autoclose runs only detached from the close-signal hook, never inside a session"
  [ "$(cfg term.close_on_read on)" = on ] || die 3 "term.close_on_read is off"
  fin="$LOCAL_DIR/finished/$sid"
  [ -f "$fin" ] || die 3 "run $sid has no final record here ($fin)"
  repo=$(sed -n 's/^repo=//p' "$fin" | head -1); issue=$(sed -n 's/^issue=//p' "$fin" | head -1)
  printf '%s' "$repo" | grep -Eq '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$' && case "$issue" in ''|*[!0-9]*) false ;; esac ||
    die 3 "the final record of run $sid cannot be read"
  mkdir -p "$LOCAL_DIR/close"; lockd="$LOCAL_DIR/close/$sid.lock"
  mkdir "$lockd" 2>/dev/null || die 3 "another closer runs for $sid"
  ac_end() { # ac_end <result>: one log line (the seconds since the read answer), the lock dropped
    jq -cn --arg s "$sid" --arg t "$tty" --arg r "$1" --argjson at "$(date +%s)" --argjson ra "$ra" \
      '{time: $at, session: $s, event: "autoclose", tty: $t, result: $r, seconds: ($at - $ra)}' >> "$LOCAL_DIR/close/log.jsonl" 2>/dev/null
    rmdir "$lockd" 2>/dev/null; echo "$1"
  }
  newer_prompt() { # a prompt after the read answer (a new task, a message, a cron) cancels this closer
    local p
    p=$(head -1 "$LOCAL_DIR/close/$sid.prompt" 2>/dev/null); case "$p" in ''|*[!0-9]*) return 1 ;; esac
    [ "$p" -gt "$ra" ]
  }
  grace=$(cfg term.close_on_read.grace 10); case "$grace" in ''|*[!0-9]*) grace=10 ;; esac
  sleep "$grace"   # the turn's last lines and the box (a suggestion is drawn after the turn) settle
  newer_prompt && { ac_end "kept: a new prompt came after the read answer"; return 0; }
  if [ -n "$ccwd" ]; then   # a Codex tab (its hooks run with no tab): the one codex tab in that folder showing that reply
    # The thread's own title (Codex draws it in the tab's footer) and the reply's last line must both show, and a
    # tab recorded for another thread with the same process is never relabelled
    ctitle=$(be_codex_title "${CODEX_HOME:-$HOME/.codex}" "$sid") && [ -n "$ctitle" ] ||
      { ac_end "kept: the title of Codex thread $sid cannot be read"; return 0; }
    cands=""
    while read -r p t; do
      case "$t" in ''|*[!A-Za-z0-9]*) continue ;; esac
      [ "$(be_pid_cwd "$p")" = "$ccwd" ] || continue
      ct=$(jq -r '"\(.id // "") \(.pid // "")"' "$LOCAL_DIR/codex-threads/$t" 2>/dev/null) || ct=""
      [ -n "$ct" ] && [ "${ct#* }" = "$p" ] && [ "${ct%% *}" != "$sid" ] && continue
      scr=$(be_screen "$t" "" 2>/dev/null | tr -s ' \n' ' ') || continue
      printf '%s' "$scr" | grep -qF -- "$(printf '%s' "$clast" | tr -s ' ' ' ')" || continue
      codex_title_shown "$scr" "$ctitle" || continue
      cands="$cands$p $t
"
    done <<EOF
$(be_codex_tabs)
EOF
    [ "$(printf '%s' "$cands" | grep -c .)" = 1 ] ||
      { ac_end "kept: $(printf '%s' "$cands" | grep -c .) Codex tabs in $ccwd show that reply, not exactly one"; return 0; }
    read -r pid tty <<EOF
$cands
EOF
    # the thread record session-start writes when it can (rule: a Codex tab is acted on only with one)
    codex_record_write "$tty" "$sid" "$pid" "$ccwd" || { ac_end "kept: no thread record could be written"; return 0; }
  fi
  # the tab still runs the session that answered: the same process on the same tty, holding that session id
  [ "$(be_pid_tty "$pid" 2>/dev/null)" = "$tty" ] || { ac_end "kept: the session process left $tty"; return 0; }
  [ "$(first_base "$(be_pid_cmd "$pid" 2>/dev/null)")" = codex ] && kind=codex
  if [ "$kind" = codex ]; then
    ct=$(codex_thread "$tty" "$pid") && [ "${ct%%"$US"*}" = "$sid" ] || { ac_end "kept: the Codex tab on $tty has no record of thread $sid"; return 0; }
  else
    sf=$(session_of_pid "$pid") && [ "${sf%%"$US"*}" = "$sid" ] || { ac_end "kept: the process on $tty does not hold session $sid"; return 0; }
  fi
  reg=$(reg_read -r --arg t "$tty" --arg p "$pid" '[.[] | select(.closed == null and .tty == $t and ((.pid // "") | tostring) == $p)] | last
    | if . == null then "" elif .adopted == true then "owner" else "worker" end')
  args=(close "$tty" --issue "$issue" --repo "$repo")
  if [ "$reg" != worker ]; then
    [ "$(cfg term.close_on_read.owner_tabs on)" = on ] || { ac_end "kept: the owner's own tab (term.close_on_read.owner_tabs=off)"; return 0; }
    args+=(--adopt)
  fi
  while :; do   # a turn still running is waited for (one minute at most), never interrupted
    newer_prompt && { ac_end "kept: a new prompt came after the read answer"; return 0; }
    out=$("$TERM_SH_DIR/term.sh" "${args[@]}" 2>&1); rc=$?
    case "$out" in
      *"a turn is running"*) [ $i -lt 6 ] || break; i=$((i + 1)); sleep 10 ;;
      # a screen caught mid-redraw reads back wrong once: one more probe after a pause (an x left behind reads
      # as a draft then, and the tab is kept)
      *"box=unsure"*|*"differs after the probe"*|*"did not read back"*) [ "${again:-0}" = 0 ] || break; again=1; sleep 8 ;;
      *) break ;;
    esac
  done
  ac_end "$( [ $rc = 0 ] && echo closed || echo kept ): $(printf '%s' "$out" | tr '\n' ' ' | cut -c1-300)"
}

status_minutes() { # status_minutes <pid> -> whole minutes since the Claude Code session last changed its status (busy,
  # idle, waiting at a question), from its session file; empty when unknown (a Codex tab, no file)
  local d f t
  case "$1" in ''|*[!0-9]*) return 0 ;; esac
  while IFS= read -r d; do
    f="$d/$1.json"; [ -f "$f" ] || continue
    t=$(jq -r '(.statusUpdatedAt // .updatedAt // empty) | floor' "$f" 2>/dev/null) || continue
    case "$t" in ''|*[!0-9]*) continue ;; esac
    echo $(( ($(date +%s) - t / 1000) / 60 )); return 0
  done <<EOF
$(session_dirs)
EOF
}

cmd_finished() { # which tabs of this home's registry close would accept; sends no key, writes nothing, closes nothing
  # --probe: a tab that passed every other check and shows text in its box (unsure:box) gets the box probe,
  # as close would run it: empty or suggestion -> closable, a draft -> keep:draft, else unsure:box stays
  local json=0 probe=0 tabs e
  while [ $# -gt 0 ]; do
    case "$1" in --json) json=1; shift ;; --probe) probe=1; shift ;; *) die 2 "usage: finished [--json] [--probe]" ;; esac
  done
  need_helpers
  find_caller
  tabs=$(be_tabs)
  while IFS= read -r e; do
    [ -n "$e" ] || continue
    finished_verdict "$e" "$tabs"
    if [ "$probe" = 1 ] && [ "$F_VERDICT" = unsure:box ]; then
      load_entry "$e"; T_TAB=$(printf '%s\n' "$tabs" | awk -v t="$T_TTY" '$2 == t && !f { print $1; f = 1 }')
      if box_probe finished; then F_VERDICT=closable; elif [ "$PROBE_BOX" = draft ]; then F_VERDICT=keep:draft; fi
    fi
    if [ "$json" = 1 ]; then
      printf '%s' "$e" | jq -c --arg v "$F_VERDICT" --arg r "$F_REPO" --arg m "$(status_minutes "$(printf '%s' "$e" | jq -r '.pid // ""')")" \
        '{tty, session_id, issue, repo: (if $r == "" then null else $r end), role: (.role // "worker"), verdict: $v,
          minutes: (if $m == "" then null else ($m | tonumber) end)}'
    else
      printf '%s' "$e" | jq -r --arg v "$F_VERDICT" '"\(.tty) \(.session_id) \(.issue // "-") \($v)"'
    fi
  done <<EOF
$(reg_read -c '.[] | select(.closed == null and .tty != null)')
EOF
}

run_has_question() { # run_has_question <repo> <n> <run id>: 0 when the run's last home-log comment holds an open owner question
  local raw
  raw=$(gh api --paginate "repos/$1/issues/$2/comments?per_page=100" 2>/dev/null) || return 2
  printf '%s' "$raw" | jq -s -e --arg r "$3" '
    [(add // [])[] | .body | select(startswith("<!-- home-log run=" + $r + " "))] | last // "" |
    test("(^|\n)- Open question for the owner: ")' >/dev/null
}

cmd_resume() {
  local sid line role issue msg="" silent=0 nopt=0 rgroup rwin rplace prompt="" out
  [ $# -ge 1 ] || die 2 "usage: resume <session_id> [--message TEXT | --silent]"
  sid=$1; shift
  while [ $# -gt 0 ]; do
    case "$1" in
      --message) [ $# -ge 2 ] && [ -n "$2" ] || die 2 "resume: --message needs a text"; msg=$2; nopt=$((nopt + 1)); shift 2 ;;
      --silent) silent=1; nopt=$((nopt + 1)); shift ;;
      --timeout) shift 2 ;;   # resume does not wait
      *) die 2 "resume: unknown option '$1'" ;;
    esac
  done
  [ "$nopt" -le 1 ] || die 2 "resume: use one of --message or --silent"
  need_helpers
  resolve "$sid" any
  [ "$T_REG" = 1 ] || die 4 "no registry entry for '$sid'"
  [ -n "$T_CLOSED" ] || die 3 "session $T_SID is still open on $T_TTY"
  sid=$T_SID
  role=$(reg_read -r --arg s "$sid" '.[] | select(.session_id == $s) | .role // "worker"')
  [ "$T_MATCH" = "$T_SID" ] || [ "$T_KIND" = codex ] || [ -n "$T_MOVED" ] || die 3 "session $T_SID was not a resumable session"
  line=$(reg_read -r --arg s "$sid" '.[] | select(.session_id == $s) | .resume // empty')
  [ -n "$line" ] || die 3 "no resume command recorded for $sid"
  check_memory
  if [ "$silent" = 0 ] && [ -z "$msg" ]; then
    issue=$T_ISSUE; msg="You were resumed. Continue where you stopped."
    if [ -n "$issue" ] && [ -n "$HOME_REPO" ]; then
      run_has_question "$HOME_REPO" "$issue" "$(run_id)"
      case $? in
        0) msg="You were parked and are resumed now. Re-ask your open question with the ask tool, then continue." ;;
        2) note "cannot read issue #$issue; sending the continue message" ;;
      esac
    fi
  fi
  [ "$silent" = 1 ] || prompt=$(shq "$msg")
  # a session that was opened in a group comes back in that group's window, as open places it
  rgroup=$(reg_read -r --arg s "$sid" '.[] | select(.session_id == $s) | .group // empty')
  rwin=current
  # a role with a window of its own comes back there
  rplace=$(role_window "$role")
  [ -z "$rplace" ] && [ -n "$rgroup" ] && group_known "$rgroup" && rplace=$rgroup
  [ "$T_KIND" = codex ] || rwin=$(layout_target "$rplace" "$role" "$rgroup" "$(survey_json)")
  out=$(tmux_again "$sid") && rwin=$out
  reg_lock || die 3 "could not lock the registry"
  if [ "$role" = worker ] && [ "$(count_live_workers)" -ge "$(cfg term.max_workers 4)" ]; then
    reg_unlock; die 3 "worker cap reached; not resuming"
  fi
  reg_write --arg s "$sid" --arg o "$(now_utc)" \
    'map(if .session_id == $s then . + {closed: null, parked: false, opened: $o, pid: null, tty: null, tab: null, match: $s} else . end)' ||
    { reg_unlock; die 3 "registry write failed"; }
  reg_unlock
  if [ "$T_KIND" = codex ]; then launch_tab "$sid" "$line" "$sid" current codex "$prompt"; else launch_tab "$sid" "$line" "$sid" "$rwin" "" "$prompt"; fi
}

cmd_survey() {
  local want="" tab tty win pid kind sid cwd procs found=0 cpid
  if [ "${1:-}" = --json ]; then
    [ $# -eq 1 ] || die 2 "usage: survey --json (no other option)"
    need_helpers; survey_json; return 0
  fi
  if [ "${1:-}" = --cwd ]; then want=$(cd "${2:-}" 2>/dev/null && pwd -P) || die 2 "no such directory"; fi
  need_helpers
  procs=$(be_procs)
  while read -r tab tty win; do
    [ -n "$tty" ] || continue
    # awk reads its whole input (no early exit), so the writer never meets a closed pipe
    pid=$(printf '%s\n' "$procs" | awk -v t="$tty" '$2 == t && !f { n = split($3, p, "/"); if (p[n] == "claude") { print $1; f = 1 } }')
    if [ -n "$pid" ]; then kind=claude
    else
      kind=shell
      cpid=$(tty_pids "$tty" codex "$procs")
      # a Codex tab is a shell line unless its one codex process is the one its registry entry names
      if [ -n "$cpid" ] && [ "$(printf '%s\n' "$cpid" | grep -c .)" = 1 ] &&
         live_entry "$tty" "$tab" "$cpid" | jq -e '.kind == "codex"' >/dev/null 2>&1; then
        kind=codex; pid=$cpid
      else
        pid=$(printf '%s\n' "$procs" | awk -v t="$tty" '$2 == t { print $1 }' | sort -n | tail -1)
      fi
    fi
    cwd=""; [ -n "$pid" ] && cwd=$(be_pid_cwd "$pid")
    sid=-   # the registry's id only while its entry names this tab and this process (an entry of a reused tty is stale)
    [ "$kind" = shell ] || sid=$(live_entry "$tty" "$tab" "$pid" | jq -r '.session_id // "-"' 2>/dev/null)
    [ -n "$sid" ] || sid=-
    [ "$kind" = shell ] && pid=-
    if [ -n "$want" ]; then
      [ "$kind" = claude ] && [ "$cwd" = "$want" ] || continue
    fi
    found=1
    echo "$tty ${pid:--} $kind $sid ${cwd:--}"
  done <<EOF
$(be_tabs)
EOF
  [ -z "$want" ] || [ "$found" = 1 ]
}

. "$TERM_SH_DIR/sessions.sh"
. "$TERM_SH_DIR/freeze.sh"
. "$TERM_SH_DIR/thaw.sh"
. "$TERM_SH_DIR/recover.sh"

# Sourcing with TERM_SH_LIB=1 loads the functions only (used by the tests).
if [ "${TERM_SH_LIB:-0}" = 1 ]; then return 0 2>/dev/null || exit 0; fi

VERB=${1:-}
[ -n "$VERB" ] && shift
case "$VERB" in
  open) cmd_open "$@" ;;
  screen) cmd_screen "$@" ;;
  state) cmd_state "$@" ;;
  probe) cmd_probe "$@" ;;
  send) cmd_send "$@" ;;
  park) cmd_park "$@" ;;
  resume) cmd_resume "$@" ;;
  close) cmd_close "$@" ;;
  survey) cmd_survey "$@" ;;
  finished) cmd_finished "$@" ;;
  autoclose) cmd_autoclose "$@" ;;
  freeze) cmd_freeze "$@" ;;
  thaw) cmd_thaw "$@" ;;
  reconcile) cmd_reconcile "$@" ;;
  adopt) cmd_adopt "$@" ;;
  reopen) cmd_reopen "$@" ;;
  regroup) cmd_regroup "$@" ;;
  names) cmd_names "$@" ;;
  forget) cmd_forget "$@" ;;
  *) die 2 "usage: term.sh open|screen|state|probe|send|park|resume|close|finished|survey|freeze|thaw|reconcile|adopt|reopen|forget|regroup|names ... (see the header of this script, freeze.sh, thaw.sh and recover.sh)" ;;
esac
