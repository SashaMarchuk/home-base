# shellcheck shell=bash
# sessions.sh: session identity, groups and windows for scripts/term/term.sh. Sourced by term.sh only.
#
# Identity: Claude Code writes <sessions dir>/<pid>.json (pid, sessionId, cwd, name, status) for each
# live session. term.sessions_dirs (comma-separated globs, default ${CLAUDE_CONFIG_DIR:-~/.claude}/sessions)
# says where; the profile is the name of the process's CLAUDE_CONFIG_DIR when its environment can be read, else
# the name of the folder above "sessions" (none when it is .claude).
# The session id comes from the registry (a tab this home opened), then the session file, then the
# command line. A session with no id gets no resume line ("resume: manual") and is never closed by freeze.
# When the recorded process still runs on the recorded tty and tab and its session file names another id
# (as after /clear), the session moved: the id comes from the session file, the resume line is the recorded
# one with that id ("moved_from" names the registry's id) and freeze and park update the entry (follow_session in term.sh), keeping the
# first id as "moved_from": the run on the issue was started under it.
#
# A Codex tab: the Codex SessionStart hook (scripts/hooks/session-start --surface codex) writes
# .local/codex-threads/<tty> (thread id, pid of the codex process, cwd, time). The tab has that thread id
# only while the record names the pid of the one live codex process on the tab, the id's rollout file
# exists under ${CODEX_HOME:-~/.codex}/sessions, the thread is not archived and no "cli" thread for the
# same cwd was created at or after the record's time (as after /new); the thread list is read only from
# Codex's state database. Anything else, a database that cannot be read included: no id, listed only.
#
# The calling session (the one running this script) is found by two signals: the first claude (or codex)
# process above this script's own process, and CLAUDE_CODE_SESSION_ID matched against the session files
# (CODEX_THREAD_ID against the thread records).
#
# Groups and windows (keys read from .local/config only, never from home.config):
#   term.groups=g1,g2                 the groups, in thaw order; "general" always exists and catches the rest
#   term.group.<g>.cwd=~/a,~/b        folders of the group; the longest matching prefix wins
#   term.group.<g>.home=self|<name>   where the group's freeze record goes (a name of homes.* in home.config)
# The group of a tab: its registry entry's group, else the longest cwd prefix, else general (a fallback).
# The window of a group is resolved on each open and never trusted from storage: the window holding most
# live tabs of the group, else the window cached in .local/windows.json while it still exists and holds no
# tab of another group, else a new window (then cached). With no term.groups and no --group, open uses the
# current window as before.
#   term.role.<role>.window=<name>   a window of its own for every session of that role (orchestrator, worker):
#                                    the tab is placed in the window named <name> as if it were a group, while
#                                    its group (freeze record, thaw order, selectors) stays the one above. The
#                                    window key of a tab ("place" in survey --json) is that name, else its group.
#   term.role.<role>.first=on        the tab opens as the first tab of its window (needs the mover below)
#   term.classify=<command>          for a folder no group's folders cover: "<command> <folder> <g1,g2,...>" prints
#                                    one group; anything else, a failure or a timeout keeps general (open only)
#   term.iterm_python=<path>         a Python with the iterm2 module: regroup and .first move tabs with it
#                                    (scripts/term/iterm-move.py); unset, nothing moves
# Layouts: orchestrators in one window and the rest by group (term.role.orchestrator.window=<name>); each
# orchestrator first in its group's window (term.role.orchestrator.first=on, no window key); or any mix of groups.
# The place tag: open, resume, thaw and reopen set the session variable user.home_place of a new tab to its
# place, and regroup sets it on this home's live tabs. Every home's survey reads it, so a tab another home
# opened counts by the place that home gave it, not by its folder (an orchestrator of another home stays in
# the orchestrators' window). A tab without a tag counts by its folder's group.
#
# Layout: how the sessions of one place share its window (keys read from .local/config only; iTerm2 only: a tmux
# pane, a headless run and a tab opened with --tmux are never placed). Open, resume, thaw and reopen place each new
# session by it, and regroup each tab it moves.
#   term.layout=grid:4x2              the default for every place: one tab holds a grid of panes, up to 4 across and
#                                    2 rows, filled row by row; a full tab: the next tab in the same window. Up to 8
#                                    sessions of a place are on one screen.
#   term.layout=tabs                  one session per tab (each tab one pane)
#   term.role.<role>.layout=...       the layout of every session of that role (worker, orchestrator); it wins over:
#   term.group.<g>.layout=...         the layout of the sessions of group <g>
# grid:<C>x<R>, C and R from 1 to 8. A grid tab is a tab whose panes carry the tag of that place (an untagged pane that
# runs only a login shell, as the owner's own idle shell, is allowed), as columns of rows: a pane is added there only
# (never into a tab of another place or one with an untagged pane that runs a program), and a cell a closed pane left
# is filled first; a pane whose session ended but whose shell stays open keeps its cell. The grid needs the mover (term.iterm_python,
# iterm-layout.py); without it a session opens in a tab of its own. A place with no window of its own (no term.groups,
# no role window) uses the current window and the place "general".
# Order (term.order, .local/config only): open (default: launch order) | home-first (the sessions of this home first,
# then the others) | tree (the order of the homes in home-tree.md: a home before the homes under it, as listed).
# reopen and thaw launch their sessions in that order, so a grid fills in it; after each launch and regroup the tabs of
# the window are sorted by it (a tab by the first of its panes; needs the mover).
#
# Session names: open, resume, thaw and reopen start a session with "--name <name>" (Claude Code shows it in
# the prompt box, the /resume picker and the terminal title, so the tab title follows). The name is the
# registry entry's "name" (open --name), else "Orchestrator · <home>" for an orchestrator (<home>: the repo name
# in its folder's home.config, else the folder's name), else "<this home> #<issue>" for a worker with an issue,
# else "<this home> · <folder>". An adopted tab is named by the title it had when it was adopted (not a generic one
# such as "Chat"); a session of another role (the owner's own) is not named.
#
# Window and tab names (off with term.names=off; never for a tmux pane; through iterm-name.py and term.iterm_python,
# typing nothing): after each launch the window the tab was placed in by its place gets the place's name, and a
# detached one-shot checks that the tab shows the session's name (it waits up to TERM_SH_NAME_WAIT seconds, default
# 60, for the agent to show it, and sets the tab's title only when it does not: a set title hides the agent's status
# mark). A tab opened in the current window (no groups) leaves the window's name alone. term.sh names (and regroup
# after its moves) does both for every live tab this home registered, a window only when it holds one place's tabs.
#   term.group.<g>.title=<name>      the name of group <g>'s window; a role's window is named by its own value
#   term.name_window=<command>       for a group with folders and no title: "<command> <group> <folders>" prints a
#                                    name, asked once and kept in .local/window-titles.json; empty: name-window (the
#                                    cheapest model of launch.command, term.name_model); off: the key, capitalised

US=$'\x1f'   # field separator that keeps empty fields

is_uuid() { printf '%s' "$1" | grep -Eq '^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$'; }
first_base() { printf '%s\n' "$1" | awk '{ n = split($1, p, "/"); print p[n] }'; }
launch_name() { # the process name of a Claude Code session (launch.command=codex still means claude for these tabs)
  local c; c=$(local_cfg launch.command claude); c=${c##*/}
  [ "$c" = codex ] && c=claude
  printf '%s\n' "$c"
}
tty_pids() { # tty_pids <tty> <name> [procs]: the PIDs on that tty whose command is <name>
  { if [ $# -ge 3 ]; then printf '%s\n' "$3"; else be_procs; fi; } |
    awk -v t="$1" -v c="$2" '$2 == t { n = split($3, p, "/"); if (p[n] == c) print $1 }'
}

session_globs() { # one glob per line from term.sessions_dirs, "~/" expanded
  local v d
  v=$(local_cfg term.sessions_dirs "${CLAUDE_CONFIG_DIR:-$HOME/.claude}/sessions")
  printf '%s\n' "$v" | tr ',' '\n' | while IFS= read -r d; do
    d=$(printf '%s' "$d" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//')
    [ -n "$d" ] || continue
    case "$d" in "~/"*) d="$HOME/${d#\~/}" ;; esac
    printf '%s\n' "$d"
  done
}

glob_dirs() { # glob_dirs <glob>: the folders it matches (spaces in the path are kept)
  local IFS='' d
  for d in $1; do [ -d "$d" ] && printf '%s\n' "$d"; done
  return 0
}

session_dirs() { local g; session_globs | while IFS= read -r g; do glob_dirs "$g"; done; }

pid_config_dir() { # pid_config_dir <pid> -> the CLAUDE_CONFIG_DIR in the process's environment; rc 1 when unknown
  local v
  v=$(be_pid_env "$1" | tr ' ' '\n' | sed -n 's/^CLAUDE_CONFIG_DIR=//p' | tail -1)
  [ -n "$v" ] || return 1
  printf '%s\n' "$v"
}

session_of_pid() { # session_of_pid <pid> -> "sid US status US cwd US name US profile US profile dir"; rc 1 when none
  local d f out pdir prof
  case "$1" in ''|*[!0-9]*) return 1 ;; esac
  while IFS= read -r d; do
    [ -n "$d" ] || continue
    f="$d/$1.json"
    [ -f "$f" ] || continue
    out=$(jq -r --arg p "$1" 'select((.pid | tostring) == $p)
      | [(.sessionId // ""), (.status // ""), (.cwd // ""), (.name // "")] | join("\u001f")' "$f" 2>/dev/null) || continue
    [ -n "$out" ] || continue
    pdir=$(dirname "$d")
    # the profile the process really runs under: its CLAUDE_CONFIG_DIR when its environment can be read (a sessions
    # folder may be shared by several profiles), else the name of the folder above "sessions"
    pdir=$(pid_config_dir "$1") || pdir=$(dirname "$d")
    prof=${pdir%/}; prof=${prof##*/}
    [ "$prof" = .claude ] && prof=""
    printf '%s%s%s%s%s\n' "$out" "$US" "$prof" "$US" "$pdir"
    return 0
  done <<EOF
$(session_dirs)
EOF
  return 1
}

cmdline_sid() { # cmdline_sid <command line> -> the id after --session-id, --resume or -r
  printf '%s\n' "$1" | awk '{ for (i = 1; i <= NF; i++) {
      if (($i == "--session-id" || $i == "--resume" || $i == "-r") && i < NF) { print $(i + 1); exit }
      if ($i ~ /^--(session-id|resume)=/) { sub(/^[^=]*=/, "", $i); print $i; exit } } }'
}

cmdline_opt() { # cmdline_opt <command line> <flag> -> the value of that flag ("--flag v" or "--flag=v")
  local want=$2
  [ -n "$want" ] || return 0
  set -f; set -- $1; set +f
  while [ $# -gt 0 ]; do
    if [ "$1" = "$want" ] && [ $# -gt 1 ]; then printf '%s\n' "$2"; return 0; fi
    case "$1" in "$want="*) printf '%s\n' "${1#*=}"; return 0 ;; esac
    shift
  done
}

resume_line() { # resume_line <cwd> <command line> <profile> <session id> [role] -> the line; rc 1 = resume: manual
  # Kept: launch.command, the profile flag with the profile (session file, else the command line, else
  # launch.profile.<role>), --model <alias> (command line, else launch.model), --dangerously-skip-permissions
  # when the original had it, then --resume <id>. Everything else (prompt, --add-dir, MCP flags) is dropped.
  local cwd=$1 cmd=$2 prof=$3 sid=$4 role=${5:-} flag lcmd model line from_role=0
  is_uuid "$sid" || return 1
  lcmd=$(local_cfg launch.command claude); [ "${lcmd##*/}" = codex ] && lcmd=claude
  flag=$(local_cfg launch.profile_flag)
  [ -n "$prof" ] || prof=$(cmdline_opt "$cmd" "$flag")
  if [ -z "$prof" ] && [ -n "$role" ]; then prof=$(local_cfg "launch.profile.$role"); from_role=1; fi
  if [ -n "$prof" ] && [ -z "$flag" ]; then
    [ "$from_role" = 1 ] && prof="" || return 1   # a known profile that cannot be passed: never guess
  fi
  model=$(cmdline_opt "$cmd" --model)
  printf '%s' "$model" | grep -Eq '^[a-z]+(\[1m\])?$' || model=$(local_cfg launch.model)
  printf '%s' "$model" | grep -Eq '^[a-z]+(\[1m\])?$' || model=""
  line="cd $(shq "${cwd:-.}") && $(shq "$lcmd")"
  [ -n "$prof" ] && line="$line $flag $(shq "$prof")"
  [ -n "$model" ] && line="$line --model $(shq "$model")"
  case " $cmd " in *" --dangerously-skip-permissions "*) line="$line --dangerously-skip-permissions" ;; esac
  printf '%s --resume %s\n' "$line" "$sid"
}

moved_line() { # moved_line <recorded resume line> <old id> <new id> -> that line for the new id; rc 1 when it does not name the old one
  case "$1" in
    *"--resume $2"*) printf '%s--resume %s%s\n' "${1%%"--resume $2"*}" "$3" "${1#*"--resume $2"}" ;;
    *) return 1 ;;
  esac
}

# ------------------------------------------------------------------ Codex tabs

codex_resume_line() { printf 'cd %s && codex resume %s\n' "$(shq "${1:-.}")" "$2"; }   # codex_resume_line <cwd> <thread id>

codex_record_write() { # codex_record_write <tty> <thread id> <pid> <cwd>: the record session-start writes when its hook has a tab
  mkdir -p "$LOCAL_DIR/codex-threads" 2>/dev/null || return 1
  ( umask 077; jq -n --arg id "$2" --argjson pid "$3" --arg cwd "$4" --argjson time "$(date +%s)" \
      '{id: $id, pid: $pid, cwd: $cwd, time: $time}' > "$LOCAL_DIR/codex-threads/$1.new" ) 2>/dev/null &&
    mv "$LOCAL_DIR/codex-threads/$1.new" "$LOCAL_DIR/codex-threads/$1" || { rm -f "$LOCAL_DIR/codex-threads/$1.new"; return 1; }
}

codex_title_shown() { # codex_title_shown <screen, spaces squeezed> <title>: Codex draws the thread's title in the tab's footer
  local t
  t=$(printf '%s' "$2" | tr -s ' \n' ' ' | sed 's/^ //; s/ $//' | cut -c1-40)
  [ ${#t} -ge 4 ] || return 1   # a title this short proves nothing
  printf '%s' "$1" | grep -qF -- "$t"
}

codex_find_record() { # codex_find_record <tty> <pid>: a Codex tab with no record (Codex 0.175 and later run the session-start
  # hook in a background app-server with no tab, so it cannot write one). The record is written only for exactly one
  # unarchived CLI thread in the process's folder whose title this tab shows, when no other Codex tab in that folder
  # shows it; rc 1 otherwise (the tab stays listed only)
  local cwd rows scr home id at arch src tcwd title hit="" n=0 p t o
  home=${CODEX_HOME:-$HOME/.codex}
  cwd=$(be_pid_cwd "$2"); [ -n "$cwd" ] || return 1
  rows=$(be_codex_threads "$home") || return 1
  scr=$(be_screen "$1" "" 2>/dev/null | tr -s ' \n' ' ') || return 1
  while IFS=$US read -r id at arch src tcwd; do
    [ "$arch" = 0 ] && [ "$src" = cli ] && [ "$tcwd" = "$cwd" ] && is_uuid "$id" || continue
    title=$(be_codex_title "$home" "$id") && [ -n "$title" ] || continue
    codex_title_shown "$scr" "$title" || continue
    hit=$id; n=$((n + 1))
  done <<EOF
$rows
EOF
  [ "$n" = 1 ] || return 1
  title=$(be_codex_title "$home" "$hit")
  while read -r p t; do   # the same title on another Codex tab in that folder: not this tab's proof
    [ "$t" != "$1" ] && [ "$p" != "$2" ] || continue
    [ "$(be_pid_cwd "$p")" = "$cwd" ] || continue
    o=$(be_screen "$t" "" 2>/dev/null | tr -s ' \n' ' ') || continue
    codex_title_shown "$o" "$title" && return 1
  done <<EOF
$(be_codex_tabs)
EOF
  codex_record_write "$1" "$hit" "$2" "$cwd"
}

codex_thread() { # codex_thread <tty> <pid of the one codex process on it> -> "thread id US cwd"; rc 1 = no id, listed only
  local f="$LOCAL_DIR/codex-threads/$1" id rpid at cwd home r rows
  [ -f "$f" ] || codex_find_record "$1" "$2" || return 1
  IFS=$US read -r id rpid at cwd <<EOF
$(jq -r '[(.id // ""), (.pid // "" | tostring), (.time // "" | tostring), (.cwd // "")] | join("\u001f")' "$f" 2>/dev/null)
EOF
  is_uuid "$id" && [ -n "$2" ] && [ "$rpid" = "$2" ] || return 1
  case "$at" in ''|*[!0-9]*) return 1 ;; esac
  home=${CODEX_HOME:-$HOME/.codex}
  r=""; for r in "$home"/sessions/*/*/*/rollout-*-"$id".jsonl; do [ -f "$r" ] && break; r=""; done
  [ -n "$r" ] || return 1
  rows=$(be_codex_threads "$home") || return 1
  printf '%s\n' "$rows" | awk -F"$US" -v id="$id" -v at="$at" -v cwd="$cwd" '
    $1 == id { if ($3 != 0) bad = 1; next }
    $4 == "cli" && $5 == cwd && $2 + 0 >= at + 0 { bad = 1 }
    END { exit bad }' || return 1
  printf '%s%s%s\n' "$id" "$US" "$cwd"
}

# ------------------------------------------------------------------ groups and windows

groups_list() { # the configured groups, then general
  printf '%s\n' "$(local_cfg term.groups)" | tr ',' '\n' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep . | grep -vx general
  echo general
}

group_known() { groups_list | grep -xF -- "$1" >/dev/null; }

real_dir() { # real_dir <path>: "~/" expanded and symlinks resolved when the folder exists
  local d=$1
  case "$d" in "~/"*) d="$HOME/${d#\~/}" ;; esac
  (cd "$d" 2>/dev/null && pwd -P) || printf '%s\n' "${d%/}"
}

group_of_cwd() { # group_of_cwd <cwd> -> "<group> cwd" for the longest matching prefix, else "general fallback"
  local cwd=$1 g p best="" blen=0 list
  if [ -n "$cwd" ]; then
    while IFS= read -r g; do
      list=$(local_cfg "term.group.$g.cwd")
      [ -n "$list" ] || continue
      while IFS= read -r p; do
        p=$(printf '%s' "$p" | sed 's/^[[:space:]]*//; s/[[:space:]]*$//'); [ -n "$p" ] || continue
        p=$(real_dir "$p")
        case "$cwd/" in "$p/"*) [ ${#p} -gt $blen ] && { best=$g; blen=${#p}; } ;; esac
      done <<EOF
$(printf '%s\n' "$list" | tr ',' '\n')
EOF
    done <<EOF
$(groups_list)
EOF
  fi
  if [ -n "$best" ]; then echo "$best cwd"; else echo "general fallback"; fi
}

group_repo() { # group_repo <group> -> the repo its freeze record goes to (empty when its home is unknown)
  local h
  h=$(local_cfg "term.group.$1.home" self)
  if [ "$h" = self ]; then printf '%s\n' "$HOME_REPO"; else cfg "homes.$h.repo"; fi
}

WINDOWS="$LOCAL_DIR/windows.json"

window_for_group() { # window_for_group <group or role window> <survey --json lines> -> a window id, or "new"
  local g=$1 w cached
  # a tmux pane's "window" (tmux:<session id>) is never a group's window: only iTerm2 windows are picked
  w=$(printf '%s\n' "$2" | jq -rs --arg g "$g" '[.[] | select((.place // .group) == $g and ((.window // "") | tostring | startswith("tmux:") | not))] | group_by(.window)
    | map({w: .[0].window, n: length}) | sort_by(-.n) | .[0].w // empty' 2>/dev/null)
  [ -n "$w" ] && { echo "$w"; return 0; }
  cached=$(jq -r --arg g "$g" '[.[] | select(.group == $g)] | last | .window // empty' "$WINDOWS" 2>/dev/null)
  case "$cached" in tmux:*) cached="" ;; esac
  if [ -n "$cached" ] &&
     printf '%s\n' "$2" | jq -es --arg w "$cached" 'any(.[]; .window == $w)' >/dev/null 2>&1 &&
     ! printf '%s\n' "$2" | jq -es --arg w "$cached" --arg g "$g" 'any(.[]; .window == $w and (.place // .group) != null and (.place // .group) != $g)' >/dev/null 2>&1; then
    echo "$cached"; return 0
  fi
  echo new
}

cache_window() { # cache_window <group> <window id>: remember the group's window in .local/windows.json
  local tmp cur=$WINDOWS
  [ -n "$2" ] || return 0
  [ -f "$cur" ] || cur=/dev/null
  tmp=$(mktemp "$LOCAL_DIR/windows.json.XXXXXX") || return 1
  if { [ "$cur" = /dev/null ] && echo '[]' || cat "$cur"; } |
     jq --arg g "$1" --arg w "$2" --arg c "$(now_utc)" '[.[] | select(.group != $g)] + [{group: $g, window: $w, created: $c}]' > "$tmp" 2>/dev/null; then
    mv "$tmp" "$WINDOWS"
  else
    rm -f "$tmp"; return 1
  fi
}

role_window() { # role_window <role> -> the window name term.role.<role>.window sets (.local/config only), else nothing
  local w
  case "$1" in worker|orchestrator) ;; *) return 0 ;; esac
  w=$(local_cfg "term.role.$1.window")
  [ -n "$w" ] || return 0
  printf '%s' "$w" | grep -Eq '^[A-Za-z0-9][A-Za-z0-9 ._-]*$' || { note "term.role.$1.window must be a plain name, not '$w'; ignored"; return 0; }
  printf '%s\n' "$w"
}

# ------------------------------------------------------------------ layout and order

layout_of() { # layout_of <role> <group> -> "tabs" or "grid <columns> <rows>" (see "Layout" above)
  local v=""
  case "$1" in worker|orchestrator) v=$(local_cfg "term.role.$1.layout") ;; esac
  [ -n "$v" ] || [ -z "$2" ] || v=$(local_cfg "term.group.$2.layout")
  [ -n "$v" ] || v=$(local_cfg term.layout grid:4x2)
  case "$v" in
    tabs) echo tabs ;;
    grid:[1-8]x[1-8]) v=${v#grid:}; echo "grid ${v%x*} ${v#*x}" ;;
    *) note "layout '$v' is not tabs or grid:<columns>x<rows> (1 to 8 each); tabs are used"; echo tabs ;;
  esac
}

layout_target() { # layout_target <place> <role> <group> <survey --json rows> [<tty to skip>]
  # -> where a session of that place opens: its window as window_for_group picks it ("new" or a window id), "current"
  # without a place, or "split:<pane id>:v|h:<cells>" when the layout is a grid and a grid tab of the place in that
  # window has a free cell (iterm-layout.py plan). A tab, not a pane, whenever the grid cannot be read (no mover).
  local place=$1 win
  if [ -n "$place" ]; then win=$(window_for_group "$place" "$4"); else win=current; place=general; fi
  grid_cell "$place" "$2" "$3" "$win" "$4" "${5:-}" || echo "$win"
}

grid_cell() { # grid_cell <place> <role> <group> <window id|current> <survey --json rows> [<tty to skip>]
  # -> "split:<pane id>:v|h:<cells>", the free cell of a grid tab of that place in that window; rc 1 when there is none
  # (the layout is tabs, no such tab has room, the window is new or a tmux one, or the grid cannot be read)
  local lay w ttys out c r rc
  case "$4" in new|tmux:*|"") return 1 ;; esac
  lay=$(layout_of "$2" "$3")
  [ "$lay" = tabs ] && return 1
  w=$4; [ "$w" = current ] && { w=$(be_front_window) || return 1; }
  ttys=$(printf '%s\n' "$5" | jq -r --arg w "$w" 'select((.window // "" | tostring) == $w) | .tty' 2>/dev/null)
  [ -n "$ttys" ] || return 1
  read -r _ c r <<EOF
$lay
EOF
  # shellcheck disable=SC2086 # one tty per word
  out=$(be_layout plan "$1" "$c" "$r" $ttys --layout "grid:${c}x$r" ${6:+--skip "$6"} 2>/dev/null); rc=$?
  # a tab created a moment ago can be missing from the API's view for some seconds: a "tab" answer is asked once more
  if [ "$rc" = 0 ] && [ "$out" = tab ]; then
    be_sleep "$POLL"
    # shellcheck disable=SC2086
    out=$(be_layout plan "$1" "$c" "$r" $ttys --layout "grid:${c}x$r" ${6:+--skip "$6"} 2>/dev/null); rc=$?
  fi
  case $rc in
    0) ;;
    3) note "no pane grid (term.iterm_python in .local/config, iTerm2 with its Python API on): a tab instead"; return 1 ;;
    *) return 1 ;;
  esac
  case "$out" in
    "split "*" v"|"split "*" h") set -- $out; echo "split:$2:$3:$((c * r))" ;;
    *) return 1 ;;
  esac
}

entry_layout() { # entry_layout <session id> -> its registry entry's layout as a tag value: "tabs" or "grid:<C>x<R>"
  local rg l
  [ -n "$1" ] || return 1
  rg=$(reg_read -r --arg s "$1" '[.[] | select(.session_id == $s)] | last | "\(.role // "")\u001f\(.group // "")"') || return 1
  l=$(layout_of "${rg%%"$US"*}" "${rg#*"$US"}" 2>/dev/null)
  case "$l" in grid*) set -- $l; echo "grid:$2x$3" ;; *) echo tabs ;; esac
}

grid_entry() { # grid_entry <session id>: its registry entry's layout is a grid
  case "$(entry_layout "$1")" in grid:*) return 0 ;; *) return 1 ;; esac
}

order_mode() { # -> open | home-first | tree (term.order; anything else: open, with a note)
  local v; v=$(local_cfg term.order open)
  case "$v" in open|home-first|tree) echo "$v" ;; *) note "term.order '$v' is not open, home-first or tree; open is used"; echo open ;; esac
}

tree_repos() { # the repos of home-tree.md in the order of its tree (its first fenced block), one per line
  [ -f "$HOME_ROOT/home-tree.md" ] || return 0
  awk '/^```/ { if (inb) exit; inb = 1; next } inb {
      for (i = 1; i <= NF; i++) if ($i ~ /^[A-Za-z0-9_.-]+\/[A-Za-z0-9_.-]+$/) { print $i; break } }' "$HOME_ROOT/home-tree.md"
}

order_repo() { # order_repo <cwd> <group> -> the repo of the home a session belongs to: the home.config in its folder
  # (an orchestrator runs in its home), else its group's home, else this home
  local r=""
  [ -n "$1" ] && r=$(cfg_read_file "$1/home.config" repo 2>/dev/null)
  [ -n "$r" ] || [ -z "$2" ] || r=$(group_repo "$2")
  [ -n "$r" ] || r=$HOME_REPO
  printf '%s\n' "$r"
}

order_key() { # order_key <mode> <repo> <tree repos> -> a whole number; smaller comes first
  local i
  case "$1" in
    home-first) if [ "$2" = "$HOME_REPO" ]; then echo 0; else echo 1; fi ;;
    tree) i=$(printf '%s\n' "$3" | awk -v r="$2" '$0 == r { print NR - 1; exit }'); echo "${i:-999}" ;;
    *) echo 0 ;;
  esac
}

with_order_keys() { # stdin: JSON lines with .cwd and .group -> the same lines with .okey, the session's order key
  local mode tree l
  mode=$(order_mode); tree=$(tree_repos)
  while IFS= read -r l; do
    [ -n "$l" ] || continue
    if [ "$mode" = open ]; then printf '%s\n' "$l" | jq -c '. + {okey: 0}'; continue; fi
    printf '%s\n' "$l" | jq -c --argjson k "$(order_key "$mode" "$(order_repo "$(printf '%s' "$l" | jq -r '.cwd // ""')" \
      "$(printf '%s' "$l" | jq -r '.group // .folder_group // ""')")" "$tree")" '. + {okey: $k}'
  done
}

order_window() { # order_window <tty>: sort the tabs of the window that holds it by order key (term.order); a note on failure
  local rows w args
  [ "$(order_mode)" = open ] && return 0
  rows=$(survey_json)
  w=$(printf '%s\n' "$rows" | jq -r --arg t "$1" 'select(.tty == $t) | .window // empty | tostring' | head -1)
  case "$w" in ""|tmux:*) return 0 ;; esac
  args=$(printf '%s\n' "$rows" | jq -c --arg w "$w" 'select((.window // "" | tostring) == $w and .kind != "shell")' | with_order_keys |
    jq -r '"\(.tty)=\(.okey)"' | paste -sd' ' -)
  [ -n "$args" ] || return 0
  # shellcheck disable=SC2086 # one tty=key per word
  be_layout order $args >/dev/null 2>&1 || note "the tabs of window $w were not sorted (term.order; needs term.iterm_python)"
}

# ------------------------------------------------------------------ window and tab names

TITLES="$LOCAL_DIR/window-titles.json"

names_on() { [ "$(local_cfg term.names on)" != off ]; }   # term.names=off: no window or tab is named

clean_title() { # clean_title <text> -> its first line, control characters removed, trimmed, at most 40 characters; rc 1 when empty
  local t
  t=$(printf '%s\n' "$1" | perl -CSD -ne 'chomp; s/[\x00-\x1f\x7f]//g; s/^\s+|\s+$//g; print substr($_, 0, 40); exit')
  [ -n "$t" ] || return 1
  printf '%s\n' "$t"
}

place_title() { # place_title <place> -> the window name of a group or of a role's window
  # A role's window (term.role.<role>.window) is named by that value. A group: term.group.<g>.title, else the name the
  # namer gave it once (.local/window-titles.json), else a new one from the namer (term.name_window, default
  # scripts/term/name-window; off: none; only for a group with folders), else its key with a capital first letter.
  local p=$1 t cmd
  [ -n "$p" ] || return 1
  if ! group_known "$p"; then clean_title "$p"; return; fi
  t=$(local_cfg "term.group.$p.title") && t=$(clean_title "$t") && { printf '%s\n' "$t"; return 0; }
  t=$(jq -r --arg g "$p" '.[$g] // empty' "$TITLES" 2>/dev/null) && t=$(clean_title "$t") && { printf '%s\n' "$t"; return 0; }
  cmd=$(local_cfg term.name_window); case "$cmd" in "~/"*) cmd="$HOME/${cmd#"~/"}" ;; esac
  [ -n "$cmd" ] || cmd="$TERM_SH_DIR/name-window"
  # a dry run never asks the namer (no model call, nothing kept): it shows that the namer would be asked
  if [ "${NAMES_DRY:-0}" = 1 ] && [ "$cmd" != off ] && [ -n "$(local_cfg "term.group.$p.cwd")" ]; then
    printf '(the namer names %s)\n' "$p"; return 0
  fi
  if [ "$cmd" != off ] && [ -n "$(local_cfg "term.group.$p.cwd")" ]; then
    if [ ! -x "$cmd" ]; then note "term.name_window: '$cmd' is not an executable; window '$p' is named by its key"
    elif t=$(be_namer "$cmd" "$p" "$(local_cfg "term.group.$p.cwd")") && t=$(clean_title "$t"); then
      cache_title "$p" "$t" || note "the name of window '$p' was not saved"
      printf '%s\n' "$t"; return 0
    fi
  fi
  printf '%s\n' "$p" | awk '{ print toupper(substr($0, 1, 1)) substr($0, 2) }'
}

cache_title() { # cache_title <group> <name>: remember the name the namer gave a group (.local/window-titles.json)
  local tmp cur=$TITLES
  [ -f "$cur" ] || cur=/dev/null
  tmp=$(mktemp "$LOCAL_DIR/window-titles.json.XXXXXX") || return 1
  if { [ "$cur" = /dev/null ] && echo '{}' || cat "$cur"; } | jq --arg g "$1" --arg t "$2" '. + {($g): $t}' > "$tmp" 2>/dev/null; then
    mv "$tmp" "$TITLES"
  else
    rm -f "$tmp"; return 1
  fi
}

name_tab() { # name_tab <session id> <tty> <tab id>: after a launch, name the tab's window after its place and the tab after
  # its session; a failure is a note only. The window is named at once. The tab's title is checked by a detached one-shot
  # (be_name_later) that waits up to TERM_SH_NAME_WAIT seconds (default 60) for the agent to show its name, and sets it
  # only when it does not (a set title hides the agent's status mark). TERM_SH_NAME_WAIT=0: both at once, in this call.
  local sid=$1 tty=$2 tab=$3 p wn="-" tn rc=0 wait=${TERM_SH_NAME_WAIT:-60}
  names_on || return 0
  tmux_pane "$tab" >/dev/null && return 0   # a tmux pane has no window or tab title of its own
  p=$(entry_place "$sid"); [ -n "$p" ] && wn=$(place_title "$p")
  tn=$(session_name "$sid"); [ -n "$tn" ] || tn="-"
  grid_entry "$sid" && tn="-"   # a grid tab holds several sessions: each pane shows its own name, the tab none
  [ "$wn$tn" = "--" ] && return 0
  if [ "$wait" = 0 ]; then
    be_name "$tty" "$wn" "$tn" >/dev/null; rc=$?
  else
    [ "$wn" = "-" ] || { be_name "$tty" "$wn" - >/dev/null; rc=$?; }
    [ "$rc" != 0 ] || [ "$tn" = "-" ] || { be_name_later "$tty" "$tn" "$wait"; rc=$?; }
  fi
  case "$rc" in
    0) ;;
    3) note "tab $tty and its window not named: no namer (term.iterm_python in .local/config, iTerm2 with its Python API on)" ;;
    *) note "tab $tty or its window not named (exit $rc)" ;;
  esac
  return 0
}

names_pass() { # names_pass <survey --json rows> [dry]: name every live tab this home registered after its session, and its
  # window after its place when that window holds tabs of that one place only (a shared window keeps its name).
  # Prints the namer's lines ("WINDOW|TAB <tty> same|named|split <name>"), or "NAME" lines on a dry run; rc 3 = no namer.
  local rows=$1 dry=${2:-0} tty tab sid p one wn tn rc=0 r NAMES_DRY=${2:-0}
  names_on || return 0
  while IFS=$US read -r tty tab sid p one; do
    [ -n "$tty" ] || continue
    wn="-"; [ -n "$p" ] && [ "$one" = 1 ] && wn=$(place_title "$p")
    tn=$(session_name "$sid"); [ -n "$tn" ] || tn="-"
    grid_entry "$sid" && tn="-"
    [ "$wn$tn" = "--" ] && continue
    if [ "$dry" = 1 ]; then echo "NAME $tty window '$wn' tab '$tn'"; continue; fi
    be_name "$tty" "$wn" "$tn"; r=$?
    if [ "$r" = 3 ]; then
      note "no namer (term.iterm_python in .local/config, iTerm2 with its Python API on); no window or tab was named"; return 3
    fi
    [ "$r" = 0 ] || { echo "SKIP $tty: not named (exit $r)"; rc=1; }
  done <<EOF
$(printf '%s\n' "$rows" | jq -sr '
    map(select((.window // "") | tostring | startswith("tmux:") | not) | . + {k: (.place // .group // .folder_group)})
    | . as $all
    | ($all | map(select(.kind != "shell" and .k != null)) | group_by(.window)
        | map({key: (.[0].window | tostring), value: ([.[].k] | unique | length)}) | from_entries) as $n
    | $all[] | select(.registered and (.registry_stale | not) and .kind != "shell")
    | [.tty, .tab, (.session_id // ""), (.k // ""), (if $n[.window | tostring] == 1 then "1" else "0" end)] | join("\u001f")')
EOF
  return $rc
}

# ------------------------------------------------------------------ session names

MIDDOT=$'\xc2\xb7'

home_name() { # home_name <dir> -> the repo name in <dir>/home.config, else the folder's name
  local r
  r=$(cfg_read_file "$1/home.config" repo 2>/dev/null) || r=""
  r=${r##*/}
  [ -n "$r" ] || r=$(basename "$1")
  printf '%s\n' "$r"
}

session_name() { # session_name <session id> -> the name its launch passes with --name; nothing when it gets none
  local e role cwd issue name adopted h
  e=$(reg_read -c --arg s "$1" '[.[] | select(.session_id == $s)] | last // empty')
  [ -n "$e" ] || return 0
  IFS=$US read -r role cwd issue name adopted <<EOF
$(printf '%s' "$e" | jq -r '[(.role // ""), (.cwd // ""), (.issue // "" | tostring), (.name // ""), (if .adopted == true then "1" else "0" end)] | join("\u001f")')
EOF
  # an adopted tab is named only by the name recorded when it was adopted (its own title then)
  # a generic name (a fresh or resumed session's "Chat", the command's or a shell's name) names nothing
  printf '%s' "$name" | grep -Eqix 'chat|claude|codex|-?(zsh|bash|sh|ksh|fish)' && name=""
  if [ "$adopted" = 1 ]; then [ -n "$name" ] || return 0; role=named; fi
  case "$role" in
    named) ;;
    orchestrator) [ -n "$name" ] || name="Orchestrator $MIDDOT $(home_name "${cwd:-.}")" ;;
    worker)
      h=${HOME_REPO##*/}; [ -n "$h" ] || h=$(basename "$HOME_ROOT")
      if [ -n "$name" ]; then :; elif [ -n "$issue" ]; then name="$h #$issue"; else name="$h $MIDDOT $(basename "${cwd:-.}")"; fi ;;
    *) return 0 ;;
  esac
  printf '%s' "$name" | LC_ALL=C tr -d '\000-\037\177'
  echo
}

named_line() { # named_line <launch line> <session id> -> the line with "--name <name>" at its end; unchanged when it gets none
  # The line is the command and its options only: the caller adds the brief or message after this (launch_tab).
  # The name goes at the end, and only when the line ends with the session's own "--session-id <id>" or
  # "--resume <id>": that option is the last word, outside every quote. Nothing inside the line (a quoted
  # folder, a profile) is searched, so text that repeats the option or the id never moves the name.
  local name
  name=$(session_name "$2")
  if [ -n "$name" ] && is_uuid "$2"; then
    case "$1" in
      *" --session-id $2"|*" --resume $2") printf '%s --name %s\n' "$1" "$(shq "$name")"; return 0 ;;
    esac
  fi
  printf '%s\n' "$1"
}

# ------------------------------------------------------------------ the calling session

CALLER_TTYS=""; IN_SESSION=0

find_caller() { # sets CALLER_TTYS (ttys found by either signal) and IN_SESSION
  local pid n=0 cmd name tty d f p
  CALLER_TTYS=""; IN_SESSION=0
  name=$(launch_name)
  [ -n "${CLAUDE_CODE_SESSION_ID:-}${CODEX_THREAD_ID:-}" ] && IN_SESSION=1
  pid=$(be_self_pid)
  while [ $n -lt 64 ]; do   # signal 1: the first claude process above this one
    case "$pid" in ''|*[!0-9]*) break ;; esac
    [ "$pid" -gt 1 ] || break
    cmd=$(be_pid_cmd "$pid") || break
    if [ "$(first_base "$cmd")" = "$name" ] || [ "$(first_base "$cmd")" = codex ]; then
      IN_SESSION=1
      tty=$(be_pid_tty "$pid"); [ -n "$tty" ] && CALLER_TTYS="$CALLER_TTYS $tty"
      break
    fi
    pid=$(be_pid_ppid "$pid"); n=$((n + 1))
  done
  if [ -n "${CLAUDE_CODE_SESSION_ID:-}" ]; then   # signal 2: the session id named by the environment
    while IFS= read -r d; do
      [ -n "$d" ] || continue
      for f in "$d"/*.json; do
        [ -f "$f" ] || continue
        p=$(jq -r --arg s "$CLAUDE_CODE_SESSION_ID" 'select(.sessionId == $s) | .pid // empty' "$f" 2>/dev/null)
        case "$p" in ''|*[!0-9]*) continue ;; esac
        cmd=$(be_pid_cmd "$p") || continue
        [ "$(first_base "$cmd")" = "$name" ] || continue
        tty=$(be_pid_tty "$p"); [ -n "$tty" ] && CALLER_TTYS="$CALLER_TTYS $tty"
      done
    done <<EOF
$(session_dirs)
EOF
  fi
  if [ -n "${CODEX_THREAD_ID:-}" ]; then   # signal 2 for Codex: the thread id named by the environment
    for f in "$LOCAL_DIR"/codex-threads/*; do
      [ -f "$f" ] || continue
      p=$(jq -r --arg s "$CODEX_THREAD_ID" 'select(.id == $s) | .pid // empty' "$f" 2>/dev/null)
      case "$p" in ''|*[!0-9]*) continue ;; esac
      cmd=$(be_pid_cmd "$p") || continue
      [ "$(first_base "$cmd")" = codex ] && [ "$(be_pid_tty "$p")" = "${f##*/}" ] || continue
      CALLER_TTYS="$CALLER_TTYS ${f##*/}"
    done
  fi
  return 0
}

is_caller() { case " $CALLER_TTYS " in *" $1 "*) return 0 ;; esac; return 1; }

# ------------------------------------------------------------------ survey --json

live_entry() { # live_entry <tty> <tab id> <pid> -> the open registry entry that speaks for this live tab; empty when none
  # The same test as tab_json: the entry names this tty, the live tab (or no tab yet) and the live process. After a
  # reboot or a crash ttys are reused, so an entry that matches by tty alone may name a dead session.
  [ -n "$3" ] || return 0
  reg_read -c --arg t "$1" --arg tab "$2" --arg p "$3" \
    '[.[] | select(.tty == $t and .closed == null and (.tab == null or .tab == $tab) and ((.pid // "") | tostring) == $p)] | last // empty'
}

tab_json() { # tab_json <tab id> <tty> <window> <procs> [title] [tag]: one JSON object for a live tab
  # [tag]: the place another home's term.sh gave the tab (user.home_place); it speaks for a tab this home did not open
  local tab=$1 tty=$2 win=$3 procs=$4 title=${5:-} tag=${6:-} place="" name pids n=0 pid="" kind=shell cmd="" cwd="" sid="" src=none
  local sf="" status="" prof="" pdir="" sname="" entry="" reg=false issue="" role="" adopted=false resume="" caller=false
  local group="" gfrom="" stale=false ct="" moved="" fgroup="" fgfrom=""
  name=$(launch_name)
  pids=$(tty_pids "$tty" "$name" "$procs")
  n=$(printf '%s\n' "$pids" | grep -c .)
  if [ "$n" -ge 1 ]; then
    kind=claude; pid=$(printf '%s\n' "$pids" | head -1)
  else
    pids=$(tty_pids "$tty" codex "$procs")
    if [ -n "$pids" ]; then kind=codex; n=$(printf '%s\n' "$pids" | grep -c .); pid=$(printf '%s\n' "$pids" | head -1); fi
  fi
  if [ "$kind" = codex ] && [ "$n" = 1 ]; then   # a thread id only from a record that matches the live tab
    cmd=$(be_pid_cmd "$pid" | head -1)
    cwd=$(be_pid_cwd "$pid")
    entry=$(reg_read -c --arg t "$tty" --arg tab "$tab" '[.[] | select(.tty == $t and .closed == null and (.tab == null or .tab == $tab))] | last // empty')
    if ct=$(codex_thread "$tty" "$pid"); then
      sid=${ct%%"$US"*}; src=codex-record
      [ -n "$cwd" ] || cwd=${ct#*"$US"}
      resume=$(codex_resume_line "${ct#*"$US"}" "$sid")
    fi
    if [ -n "$entry" ]; then
      reg=true
      issue=$(printf '%s' "$entry" | jq -r '.issue // ""')
      role=$(printf '%s' "$entry" | jq -r '.role // "worker"')
      printf '%s' "$entry" | jq -e '.adopted == true' >/dev/null && adopted=true
      printf '%s' "$entry" | jq -e --arg p "$pid" --arg s "$sid" '(.pid | tostring) == $p and .session_id == $s' >/dev/null ||
        { stale=true; sid=""; src=none; resume=""; }
    fi
  fi
  if [ "$kind" = claude ] && [ "$n" = 1 ]; then
    cmd=$(be_pid_cmd "$pid" | head -1)
    cwd=$(be_pid_cwd "$pid")
    entry=$(reg_read -c --arg t "$tty" --arg tab "$tab" '[.[] | select(.tty == $t and .closed == null and (.tab == null or .tab == $tab))] | last // empty')
    if [ -n "$entry" ]; then
      reg=true
      issue=$(printf '%s' "$entry" | jq -r '.issue // ""')
      role=$(printf '%s' "$entry" | jq -r '.role // "worker"')
      printf '%s' "$entry" | jq -e '.adopted == true' >/dev/null && adopted=true
      if printf '%s' "$entry" | jq -e '.match == .session_id or .moved_from != null' >/dev/null; then
        sid=$(printf '%s' "$entry" | jq -r '.session_id'); src=registry
        resume=$(printf '%s' "$entry" | jq -r '.resume // ""')
      fi
      # the registry speaks for this tab only while its pid is the live one
      printf '%s' "$entry" | jq -e --arg p "$pid" '(.pid | tostring) == $p' >/dev/null || stale=true
    fi
    if [ "$stale" = true ]; then sid=""; src=none; resume=""; fi   # also when no session file is found for the live process
    if sf=$(session_of_pid "$pid"); then
      IFS=$US read -r s_sid status s_cwd sname prof pdir <<EOF
$sf
EOF
      if [ "$src" = registry ] && [ "$stale" = false ] && is_uuid "$s_sid" && [ "$s_sid" != "$sid" ]; then
        # the same process, a new session id: the session moved; a tab this home opened keeps its recorded line
        moved=$sid; resume=$(moved_line "$resume" "$sid" "$s_sid") || resume=""
        sid=""; src=none
      fi
      if [ -z "$sid" ] && is_uuid "$s_sid"; then sid=$s_sid; src=file; fi
      [ -n "$cwd" ] || cwd=$s_cwd
    fi
    if [ -z "$sid" ]; then
      sid=$(cmdline_sid "$cmd")
      if is_uuid "$sid"; then src=cmdline; else sid=""; fi
    fi
    # a stale entry names another session: neither its role (a profile) nor its group speaks for this one
    [ "$stale" = true ] && role=""
    [ -n "$resume" ] || resume=$(resume_line "$cwd" "$cmd" "$prof" "$sid" "$role") || resume=""
    # a group the entry took from the folder follows today's folder keys; a chosen one (--group, classify) stays
    group=""; [ "$stale" = true ] || group=$(printf '%s' "$entry" | jq -r 'select(.group_from != "cwd" and .group_from != "fallback") | .group // empty' 2>/dev/null)
    if [ -n "$group" ]; then gfrom=$(printf '%s' "$entry" | jq -r '.group_from // "registry"'); else read -r group gfrom <<EOF
$(group_of_cwd "$cwd")
EOF
    fi
  fi
  # a codex tab keeps no group (freeze and thaw do not select it by group); its folder's group is reported apart,
  # for regroup only, when a group's folders name it
  fgroup=""
  if [ "$kind" = codex ] && [ -z "$group" ] && [ -n "$cwd" ]; then
    read -r fgroup fgfrom <<EOF
$(group_of_cwd "$cwd")
EOF
    [ "$fgfrom" = cwd ] || fgroup=""
  fi
  is_caller "$tty" && caller=true
  place=$(role_window "$role")
  if [ "$kind" != shell ] && [ -n "$tag" ] && { [ "$reg" = false ] || [ "$stale" = true ]; }; then place=$tag; fi
  jq -nc --arg tty "$tty" --arg win "$win" --arg tab "$tab" --arg pid "$pid" --arg kind "$kind" --argjson n "$n" \
    --arg cmd "$cmd" --arg sid "$sid" --arg src "$src" --arg prof "$prof" --arg pdir "$pdir" --arg status "$status" \
    --arg cwd "$cwd" --arg name "$sname" --argjson reg "$reg" --arg issue "$issue" --arg role "$role" \
    --argjson adopted "$adopted" --arg resume "$resume" --argjson caller "$caller" --arg group "$group" --arg gfrom "$gfrom" --argjson stale "$stale" --arg moved "$moved" --arg place "$place" --arg tag "$tag" --arg fgroup "$fgroup" --arg title "$title" \
    '{tty: $tty, window: $win, tab: $tab, title: $title, pid: (if $pid == "" then null else ($pid | tonumber) end), kind: $kind,
      processes: $n, command: $cmd, session_id: (if $sid == "" then null else $sid end), id_from: $src,
      profile: $prof, profile_dir: $pdir, status: (if $status == "" then null else $status end), cwd: $cwd,
      name: $name, registered: $reg, issue: (if $issue == "" then null else ($issue | tonumber) end),
      role: (if $role == "" then null else $role end), adopted: $adopted,
      resume: (if $resume == "" then null else $resume end), caller: $caller,
      group: (if $group == "" then null else $group end), group_from: (if $gfrom == "" then null else $gfrom end),
      place: (if $place != "" then $place elif $group == "" then null else $group end),
      tag: (if $tag == "" then null else $tag end),
      folder_group: (if $fgroup == "" then null else $fgroup end),
      registry_stale: $stale, moved_from: (if $moved == "" then null else $moved end)}'
}

tab_title() { # tab_title <tab id> <be_titles output> -> the title the owner sees, without the status glyph and " (claude)"
  # The glyph: one leading character of the sets Claude Code draws (a spinner in Braille, a dingbat, a shape, a dot)
  printf '%s\n' "$2" | awk -F '\t' -v t="$1" '$1 == t && !f { sub(/^[^\t]*\t/, ""); print; f = 1 }' |
    perl -CSD -pe 's/^[\x{2800}-\x{28FF}\x{2700}-\x{27BF}\x{25A0}-\x{25FF}\x{2022}\x{00B7}*]\s+//; s/\s+\([A-Za-z0-9._-]+\)\s*$//; s/[\x00-\x1f\x7f]//g'
}

tab_tag() { # tab_tag <tab id> <be_tags output> -> the place tag of that tab (a plain name only), else nothing
  printf '%s\n' "$2" | awk -F '\t' -v t="$1" '$1 == t && !f { print $2; f = 1 }' | grep -E '^[A-Za-z0-9][A-Za-z0-9 ._-]*$' || true
}

retry_read() { # retry_read <reader>: a read that fails while tabs open, close or move is tried again (3 tries)
  local n=0 out
  while [ $n -lt 3 ]; do out=$("$1" 2>/dev/null) && { printf '%s\n' "$out"; return 0; }; n=$((n + 1)); be_sleep 1; done
  return 1
}

survey_json() { # one JSON line per live tab
  local procs tab tty win titles tags
  find_caller
  procs=$(be_procs)
  titles=$(retry_read be_titles) || titles=""
  if [ -n "${SURVEY_TAGS_READ:-}" ]; then tags=$SURVEY_TAGS   # the caller read them already (regroup plans on one read)
  else tags=$(retry_read be_tags) || { tags=""; note "the place tags cannot be read; tabs count by their folders"; }; fi
  while read -r tab tty win; do
    [ -n "$tty" ] || continue
    tab_json "$tab" "$tty" "${win:-}" "$procs" "$(tab_title "$tab" "$titles")" "$(tab_tag "$tab" "$tags")"
  done <<EOF
$(be_tabs)
EOF
}
