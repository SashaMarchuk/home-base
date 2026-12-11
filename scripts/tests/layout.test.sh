#!/bin/bash
# Tests for the session layout (pane grids, tabs, order) in scripts/term: the grid planner iterm-layout.py against a
# stand-in iterm2 module (stubs/iterm2), and the verbs open, resume, reopen, thaw and regroup against the fake backend.
# No real tab is touched, nothing is signalled. Exit 0 when all pass.
set -u
ROOT=$(cd "$(dirname "$0")/../.." && pwd -P)
TERM_SH="$ROOT/scripts/term/term.sh"
LAYOUT="$ROOT/scripts/term/iterm-layout.py"
mkdir -p "$ROOT/.local"
T=$(mktemp -d "$ROOT/.local/layout-test.XXXXXX") || exit 1
trap 'rm -rf "$T"' EXIT

PASS=0; FAIL=0
ok() { PASS=$((PASS + 1)); }
bad() { FAIL=$((FAIL + 1)); echo "FAIL: $*" >&2; }
check() { local name=$1; shift; if "$@" >>"$T/check.log" 2>&1; then ok; else bad "$name"; fi; }
not() { ! "$@"; }

# ---------------------------------------------------------------- the planner (iterm-layout.py)
PY=$(command -v python3 || true)
if [ -z "$PY" ]; then
  echo "layout: no python3; the planner tests are skipped" >&2
else
  export ITERM2_FAKE="$T/app.json" ITERM2_FAKE_LOG="$T/api.log"
  lay() { : > "$ITERM2_FAKE_LOG"; PYTHONDONTWRITEBYTECODE=1 PYTHONPATH="$ROOT/scripts/tests/stubs" "$PY" "$LAYOUT" "$@" 2>"$T/py.err"; }
  app() { printf '%s\n' "$1" > "$ITERM2_FAKE"; }
  p() { printf '{"s":"%s","tty":"/dev/%s","place":"%s"}' "$1" "$1" "${2:-P}"; }   # p <id> [place]: a pane on tty <id>
  one() { printf '{"id":"%s","root":%s}' "$1" "$2"; }                              # one <tab id> <node>: a tab
  row() { local IFS=,; printf '{"v":true,"c":[%s]}' "$*"; }                        # row <node>...: side by side
  col() { local IFS=,; printf '{"v":false,"c":[%s]}' "$*"; }                       # col <node>...: stacked
  SHP='{"s":"sh","tty":"/dev/sh"}'                                                    # an untagged pane (a shell)

  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(p a)")]}]}"
  check "plan: a lone pane gets a column right of it" [ "$(lay plan P 4 2 a)" = "split a v" ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(row "$(p a)" "$(p b)" "$(p c)")")]}]}"
  check "plan: the first row fills up to the columns" [ "$(lay plan P 4 2 a)" = "split c v" ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(row "$(p a)" "$(p b)" "$(p c)" "$(p d)")")]}]}"
  check "plan: a full first row: the second row starts under the first column" [ "$(lay plan P 4 2 a)" = "split a h" ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(row "$(col "$(p a)" "$(p e)")" "$(p b)" "$(p c)" "$(p d)")")]}]}"
  check "plan: the second row goes on column by column" [ "$(lay plan P 4 2 a)" = "split b h" ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(row "$(col "$(p a)" "$(p e)")" "$(col "$(p b)" "$(p f)")" "$(p c)" "$(col "$(p d)" "$(p h)")")")]}]}"
  check "plan: a cell a closed pane left is filled first" [ "$(lay plan P 4 2 a)" = "split c h" ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(row "$(col "$(p a)" "$(p e)")" "$(col "$(p b)" "$(p f)")" "$(col "$(p c)" "$(p g)")")")]}]}"
  check "plan: a column whose panes all closed is not made again (iTerm2 would nest it): the next tab" [ "$(lay plan P 4 2 a)" = tab ]
  lp() { printf '{"s":"%s","tty":"/dev/%s","place":"P","layout":"%s"}' "$1" "$1" "$2"; }
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(lp a tabs)"),$(one t2 "$(lp b grid:4x2)"),$(one t3 "$(p c)")]}]}"
  check "plan: a pane of the place that wants a tab of its own keeps its tab out of a grid" [ "$(lay plan P 4 2 a --layout grid:4x2)" = "split b v" ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(lp a tabs)"),$(one t3 "$(p c)")]}]}"
  check "plan: a pane tagged before layouts existed (no layout tag) still counts" [ "$(lay plan P 4 2 a --layout grid:4x2)" = "split c v" ]
  G8="$(row "$(col "$(p a)" "$(p e)")" "$(col "$(p b)" "$(p f)")" "$(col "$(p c)" "$(p g)")" "$(col "$(p d)" "$(p h)")")"
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$G8")]}]}"
  check "plan: 8 panes in a 4x2 grid: the 9th session gets a tab" [ "$(lay plan P 4 2 a)" = tab ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$G8"),$(one t2 "$(p i)")]}]}"
  check "plan: the next tab of the place takes the 9th" [ "$(lay plan P 4 2 a)" = "split i v" ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(row "$(p a)" "$(p x Other)")"),$(one t2 "$(p b Other)")]}]}"
  check "plan: never a tab holding a pane of another place" [ "$(lay plan P 4 2 a)" = tab ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(row "$(p a)" "$SHP")")]}]}"
  check "plan: never a tab holding an untagged pane that is not a lone shell" [ "$(lay plan P 4 2 a)" = tab ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(col "$(row "$(p a)" "$(p b)")" "$(p c)")")]}]}"
  check "plan: never a tab of another shape (rows of columns)" [ "$(lay plan P 4 2 a)" = tab ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(col "$(p a)" "$(p b)")")]}]}"
  check "plan: one column of rows is a grid of one column" [ "$(lay plan P 1 3 a)" = "split b h" ]
  check "plan: and a full one at its rows" [ "$(lay plan P 1 2 a)" = tab ]
  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(p a)")]},{\"id\":\"w2\",\"tabs\":[$(one t2 "$(p b)")]}]}"
  check "plan: only the window of the first listed tty that has a tab" [ "$(lay plan P 4 2 gone b)" = "split b v" ]
  check "plan: --skip leaves out the tab of a pane that is about to move" [ "$(lay plan P 4 2 b --skip b)" = tab ]
  lay plan P 4 2 nowhere >/dev/null
  check "plan: no tab on any listed tty: exit 4" [ $? = 4 ]
  lay plan P 0 2 a >/dev/null
  check "plan: a grid of 0 columns is a usage error" [ $? = 2 ]
  check "plan: it changes nothing" [ ! -s "$ITERM2_FAKE_LOG" ]

  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(p a)")]},{\"id\":\"w2\",\"tabs\":[$(one t2 "$(p b)"),$(one t3 "$(p c)")]}]}"
  check "move: prints MOVED" [ "$(lay move b a v)" = "MOVED b" ]
  check "move: a column: right of the pane (before false)" [ "$(jq -c '[.session, .destination, .vertical, .before]' "$ITERM2_FAKE_LOG")" = '["b","a",true,false]' ]
  lay move c a h >/dev/null
  check "move: a row: under the pane (iTerm2 reads before the other way)" [ "$(jq -c '[.vertical, .before]' "$ITERM2_FAKE_LOG")" = '[false,true]' ]
  lay move zz a v >/dev/null
  check "move: no tab on the tty: exit 4" [ $? = 4 ]
  lay move b nopane v >/dev/null
  check "move: no such pane: exit 4" [ $? = 4 ]

  app "{\"windows\":[{\"id\":\"w1\",\"tabs\":[$(one t1 "$(p a)"),$(one t2 "$(p b)"),$(one t3 "$(row "$(p c)" "$(p d)")"),$(one t4 "$SHP")]}]}"
  check "order: sorted by key, a tab by its smallest pane" [ "$(lay order a=2 b=1 c=3 d=0)" = "ORDERED w1" ]
  check "order: an unlisted tab stays after the tab before it" [ "$(jq -c .tabs "$ITERM2_FAKE_LOG")" = '["t3","t4","t2","t1"]' ]
  check "order: equal keys keep their order" [ "$(lay order a=0 b=0 c=0)" = "SAME w1" ]
  lay order a >/dev/null
  check "order: a pair without a key is a usage error" [ $? = 2 ]
fi

# ---------------------------------------------------------------- the verbs (fake backend)
export HOME_ROOT="$T/home"
export TERM_SH_BACKEND=fake TERM_FAKE_DIR="$T/fake"
export TERM_SH_POLL=0.05 TERM_SH_SETTLE=0 TERM_SH_OPEN_WAIT=1 TERM_SH_EXIT_WAIT=1 TERM_SH_LOCK_TIMEOUT=1 TERM_SH_NAME_WAIT=0
export TERM_SH_HOME_LOG="$ROOT/scripts/home-log" HOME_LOG_SETTLE=0
export PATH="$ROOT/scripts/tests/stubs:$PATH" GH_STUB_DIR="$T/ghstore"
unset GH_CONFIG_DIR CLAUDE_CODE_SESSION_ID CLAUDE_CONFIG_DIR CODEX_THREAD_ID GH_STUB_FAIL_MATCH
REG="$HOME_ROOT/.local/registry.json"
mkdir -p "$HOME_ROOT/.local"
W1="$T/work/g1"; W2="$T/work/g2"
mkdir -p "$W1" "$W2"
printf '%s\n' repo=test/home labels.needs_owner=needs-test homes.kid.repo=test/kid homes.kid.role=child > "$HOME_ROOT/home.config"
H1="$T/work/kid"; mkdir -p "$H1"; printf '%s\n' repo=test/kid > "$H1/home.config"
H0="$T/work/self"; mkdir -p "$H0"; printf '%s\n' repo=test/home > "$H0/home.config"
printf '%s\n' '# Home tree' '' '```text' 'test/home   the top' '└── test/kid   below it' '```' > "$HOME_ROOT/home-tree.md"

ts() { /bin/bash "$TERM_SH" "$@"; }
config() { printf '%s\n' terminal_helpers=on term.max_workers=20 term.min_free_pct=0 term.close_on_read=off "term.sessions_dirs=$TERM_FAKE_DIR/profiles/*/sessions" "$@" > "$HOME_ROOT/.local/config"; }
reset() { rm -rf "$TERM_FAKE_DIR" "$REG" "$GH_STUB_DIR" "$HOME_ROOT/.local/windows.json" "$HOME_ROOT/.local/freeze"; mkdir -p "$TERM_FAKE_DIR" "$GH_STUB_DIR"; config "$@"; }
tabdir() { echo "$TERM_FAKE_DIR/tabs/$1"; }
win_of() { cat "$(tabdir "$1")/window"; }
itab_of() { local x; x=$(cat "$(tabdir "$1")/itab" 2>/dev/null); echo "${x:-it-$1}"; }
opened() { ts open "$@" 2>>"$T/open.err" | awk '{ print $2 }'; }
panes() { local x=$1 d n=0; for d in "$TERM_FAKE_DIR"/tabs/*; do [ "$(cat "$d/itab" 2>/dev/null)" = "$x" ] && n=$((n + 1)); done; echo $n; }
GKEYS=("term.groups=g1,g2" "term.group.g1.cwd=$W1" "term.group.g2.cwd=$W2" "term.group.kid.cwd=$H1")

# default (no term.layout): a grid of 4x2 in the group's window
reset "${GKEYS[@]}"
for i in 1 2 3 4 5 6 7 8 9; do eval "t$i=\$(opened \"\$W1\" --issue $i)"; done
check "default grid: the first session opens a tab" [ "$(panes "$(itab_of "$t1")")" = 8 ]
check "default grid: sessions 2-8 are panes of that tab" [ "$(itab_of "$t8")" = "$(itab_of "$t1")" ]
check "default grid: the 9th opens the next tab" [ "$(itab_of "$t9")" != "$(itab_of "$t1")" ]
check "default grid: in the same window" [ "$(win_of "$t9")" = "$(win_of "$t1")" ]
check "default grid: columns first, then rows" [ "$(awk '{ print $3 }' "$TERM_FAKE_DIR/splits" | paste -sd' ' -)" = "v v v h h h h" ]
check "default grid: every pane is tagged with its place" [ "$(cat "$(tabdir "$t5")/place")" = g1 ]
check "default grid: nothing was typed" [ -z "$(cat "$TERM_FAKE_DIR"/tabs/*/keys 2>/dev/null)" ]
t10=$(opened "$W2")
check "default grid: another group never joins that grid" [ "$(itab_of "$t10")" != "$(itab_of "$t9")" ]
check "default grid: it opens its own window" [ "$(win_of "$t10")" != "$(win_of "$t1")" ]
check "default grid: a new window for a grid takes the screen" [ "$(grep -c . "$TERM_FAKE_DIR/fitted")" = 2 ]
check "default grid: no tab title is set on a grid pane" not grep -q '^TAB .* named' "$TERM_FAKE_DIR/names"

# reopen after a loss: the grid takes the sessions back, a closed pane's cell first
reset "${GKEYS[@]}"
a=$(opened "$W1"); b=$(opened "$W1"); c=$(opened "$W1")
sb=$(jq -r --arg t "$b" '.[] | select(.tty == $t) | .session_id' "$REG")
rm -rf "$TERM_FAKE_DIR/proc/$(cat "$(tabdir "$b")/pid")"; printf closed > "$(tabdir "$b")/mode"
ts reconcile >/dev/null 2>&1
mkdir -p "$TERM_FAKE_DIR/profiles/p/projects/x"; : > "$TERM_FAKE_DIR/profiles/p/projects/x/$sb.jsonl"
out=$(ts reopen --lost 2>&1)
nb=$(printf '%s\n' "$out" | awk '/^REOPENED/ { print $3 }')
check "reopen: the lost session comes back" [ -n "$nb" ]
check "reopen: as a pane of its group's grid, not a tab of its own" [ "$(itab_of "$nb")" = "$(itab_of "$a")" ]

# resume: same placement
reset "${GKEYS[@]}"
a=$(opened "$W1" --issue 1); b=$(opened "$W1" --issue 2)
sb=$(jq -r --arg t "$b" '.[] | select(.tty == $t) | .session_id' "$REG")
rm -rf "$TERM_FAKE_DIR/proc/$(cat "$(tabdir "$b")/pid")"; printf closed > "$(tabdir "$b")/mode"
jq --arg s "$sb" 'map(if .session_id == $s then . + {closed: "x"} else . end)' "$REG" > "$REG.t" && mv "$REG.t" "$REG"
nb=$(ts resume "$sb" --silent 2>/dev/null | awk '{ print $2 }')
check "resume: back as a pane of the grid" [ "$(itab_of "$nb")" = "$(itab_of "$a")" ]

# tabs: one session per tab; mixed: orchestrators in a grid, workers in tabs
reset "${GKEYS[@]}" term.layout=tabs
a=$(opened "$W1"); b=$(opened "$W1")
check "tabs: each session its own tab" [ "$(itab_of "$a")" != "$(itab_of "$b")" ]
check "tabs: in one window" [ "$(win_of "$a")" = "$(win_of "$b")" ]
check "tabs: the grid is not asked" [ ! -s "$TERM_FAKE_DIR/layout" ]
check "tabs: a new window keeps its size" [ ! -s "$TERM_FAKE_DIR/fitted" ]
reset "${GKEYS[@]}" term.layout=tabs term.role.orchestrator.layout=grid:3x1 term.role.orchestrator.window=Orchestrators
o1=$(opened "$H0" --role orchestrator); o2=$(opened "$H1" --role orchestrator); o3=$(opened "$H0" --role orchestrator); o4=$(opened "$H1" --role orchestrator)
w1=$(opened "$W1"); w2=$(opened "$W1")
check "mixed: orchestrators share one grid tab" [ "$(itab_of "$o3")" = "$(itab_of "$o1")" ]
check "mixed: a 3x1 grid takes 3, the 4th opens a tab" [ "$(itab_of "$o4")" != "$(itab_of "$o1")" ]
check "mixed: workers each in a tab of their own" [ "$(itab_of "$w1")" != "$(itab_of "$w2")" ]
check "mixed: workers never join the orchestrators' grid" [ "$(win_of "$w1")" != "$(win_of "$o1")" ]
# a role's grid in a group's window (no role window) never takes a tab-only session's tab (Codex review)
reset "${GKEYS[@]}" term.layout=tabs term.role.orchestrator.layout=grid:4x2
w=$(opened "$W1"); o=$(opened "$W1" --role orchestrator); o2=$(opened "$W1" --role orchestrator)
check "mixed: the worker's tab is tagged with its layout" [ "$(cat "$(tabdir "$w")/layout")" = tabs ]
check "mixed: an orchestrator does not split the worker's tab" [ "$(itab_of "$o")" != "$(itab_of "$w")" ]
check "mixed: the next orchestrator joins the orchestrators' grid" [ "$(itab_of "$o2")" = "$(itab_of "$o")" ]
reset "${GKEYS[@]}" term.layout=grid:2x1 term.group.g2.layout=tabs
a=$(opened "$W2"); b=$(opened "$W2"); c=$(opened "$W1"); d=$(opened "$W1")
check "mixed: a group's own layout (tabs)" [ "$(itab_of "$a")" != "$(itab_of "$b")" ]
check "mixed: the default for the other group (grid)" [ "$(itab_of "$c")" = "$(itab_of "$d")" ]

# term.names=off: a grid tab's own title is never cleared (Codex review)
reset "${GKEYS[@]}" term.names=off
a=$(opened "$W1"); b=$(opened "$W1")
check "names off: the second session is a pane" [ "$(itab_of "$b")" = "$(itab_of "$a")" ]
check "names off: no title is cleared" not grep -q '^untitle ' "$TERM_FAKE_DIR/layout"
reset "${GKEYS[@]}"
a=$(opened "$W1"); b=$(opened "$W1")
check "names on: a tab that became a grid loses its old title" grep -q "^untitle $b" "$TERM_FAKE_DIR/layout"

# a bad value and no mover: tabs, the open still works
reset "${GKEYS[@]}" term.layout=grid:9x9
a=$(opened "$W1"); b=$(opened "$W1")
check "bad layout: tabs" [ "$(itab_of "$a")" != "$(itab_of "$b")" ]
check "bad layout: a note says so" grep -q "is not tabs or grid" "$T/open.err"
reset "${GKEYS[@]}"; : > "$TERM_FAKE_DIR/no-mover"; : > "$T/open.err"
a=$(opened "$W1"); b=$(opened "$W1")
check "no mover: the open works" [ -n "$b" ]
check "no mover: tabs" [ "$(itab_of "$a")" != "$(itab_of "$b")" ]
check "no mover: a note says so" grep -q "no pane grid" "$T/open.err"

# no groups and no role window: the current window, place general; never the caller's own tab
reset
printf 'w3' > "$TERM_FAKE_DIR/front-window"
mkdir -p "$TERM_FAKE_DIR/tabs/ttyo1"; printf 'hand-o1' > "$TERM_FAKE_DIR/tabs/ttyo1/tab"; printf claude > "$TERM_FAKE_DIR/tabs/ttyo1/mode"; printf w3 > "$TERM_FAKE_DIR/tabs/ttyo1/window"
a=$(opened "$W1"); b=$(opened "$W1")
check "no groups: the current window" [ "$(win_of "$a")" = w3 ]
check "no groups: never the caller's tab" [ "$(itab_of "$a")" != it-ttyo1 ]
check "no groups: a grid of its own beside it" [ "$(itab_of "$b")" = "$(itab_of "$a")" ]
check "no groups: tagged general" [ "$(cat "$(tabdir "$a")/place")" = general ]

# order: reopen launches in the order of the homes tree; tabs are sorted after each launch
reset "${GKEYS[@]}" term.order=tree term.role.orchestrator.window=Orchestrators
k=$(opened "$H1" --role orchestrator); s=$(opened "$H0" --role orchestrator); keep=$(opened "$W1")
check "order: each launch sorts the window's tabs" grep -q '^order ' "$TERM_FAKE_DIR/layout"
check "order: the home above has the smaller key" grep -q "^order .*$s=0" "$TERM_FAKE_DIR/layout"
check "order: the home below the larger one" grep -q "^order .*$k=1" "$TERM_FAKE_DIR/layout"
ss=$(jq -r --arg t "$s" '.[] | select(.tty == $t) | .session_id' "$REG")
for t in "$k" "$s"; do rm -rf "$TERM_FAKE_DIR/proc/$(cat "$(tabdir "$t")/pid")"; printf closed > "$(tabdir "$t")/mode"; done
ts reconcile >/dev/null 2>&1
for x in $(jq -r '.[].session_id' "$REG"); do mkdir -p "$TERM_FAKE_DIR/profiles/p/projects/x"; : > "$TERM_FAKE_DIR/profiles/p/projects/x/$x.jsonl"; done
out=$(ts reopen --lost 2>&1)
first=$(printf '%s\n' "$out" | awk '/^REOPENED/ { print $2; exit }')
check "order: tree: the home's orchestrator reopens first" [ "$first" = "$ss" ]
reset "${GKEYS[@]}" term.order=home-first term.role.orchestrator.window=Orchestrators
k=$(opened "$H1" --role orchestrator)
check "order: home-first: another home's key is 1" grep -q "^order .*$k=1" "$TERM_FAKE_DIR/layout"
reset "${GKEYS[@]}" term.order=sideways
a=$(opened "$W1" 2>/dev/null)
check "order: a bad value: no sort" not grep -q '^order ' "$TERM_FAKE_DIR/layout"
reset "${GKEYS[@]}"
a=$(opened "$W1")
check "order: open (default): no sort" not grep -q '^order ' "$TERM_FAKE_DIR/layout"

# regroup: a pane in another place's grid leaves it alone and joins its own place's grid; the grid it left stays
reset "${GKEYS[@]}"
g1=$(opened "$W1"); g2=$(opened "$W1")
y1=$(opened "$W2"); y2=$(opened "$W2"); x=$(opened "$W2")
printf '%s' "$(win_of "$g1")" > "$(tabdir "$x")/window"; printf '%s' "$(itab_of "$g1")" > "$(tabdir "$x")/itab"
out=$(ts regroup 2>&1)
check "regroup: the pane of another group moves" printf '%s' "$out" | grep -q "^MOVED $x"
check "regroup: the grid it left stays" [ "$(itab_of "$g2")" = "$(itab_of "$g1")" ]
check "regroup: only that pane left it" [ "$(itab_of "$x")" != "$(itab_of "$g1")" ]
check "regroup: it joined its group's grid" [ "$(itab_of "$x")" = "$(itab_of "$y1")" ]
check "regroup: the grid's panes were not moved" [ "$(grep -c . "$TERM_FAKE_DIR/moves" 2>/dev/null || echo 0)" = 0 ]
reset "${GKEYS[@]}"
g1=$(opened "$W1"); x=$(opened "$W1")
printf w9 > "$(tabdir "$x")/window"; printf it-solo > "$(tabdir "$x")/itab"
out=$(ts regroup 2>&1)
check "regroup: a lone tab of the group joins its grid as a pane" [ "$(itab_of "$x")" = "$(itab_of "$g1")" ]
check "regroup: by a pane move" grep -q "^move $x " "$TERM_FAKE_DIR/layout"

# thaw: frozen sessions come back as panes of their place's grid, in the order of the homes tree
hand_tab() { # hand_tab <tty> <pid> <cwd> <window>: a live Claude Code tab with its login shell
  local d="$TERM_FAKE_DIR/tabs/$1"
  mkdir -p "$d" "$TERM_FAKE_DIR/proc/$2" "$TERM_FAKE_DIR/proc/$(($2 + 5000))"
  printf 'hand-%s' "$1" > "$d/tab"; printf claude > "$d/mode"; : > "$d/box"; printf '%s' "$2" > "$d/pid"; printf '%s' "$4" > "$d/window"
  printf 'claude --model opus' > "$TERM_FAKE_DIR/proc/$2/cmd"; printf '%s' "$1" > "$TERM_FAKE_DIR/proc/$2/tty"; printf '%s' "$3" > "$TERM_FAKE_DIR/proc/$2/cwd"
  printf -- -zsh > "$TERM_FAKE_DIR/proc/$(($2 + 5000))/cmd"; printf '%s' "$1" > "$TERM_FAKE_DIR/proc/$(($2 + 5000))/tty"
  printf '%s' "$3" > "$TERM_FAKE_DIR/proc/$(($2 + 5000))/cwd"
}
sess_file() { # sess_file <pid> <session id> <cwd>
  mkdir -p "$TERM_FAKE_DIR/profiles/work/sessions" "$TERM_FAKE_DIR/profiles/work/projects/p"
  jq -n --argjson pid "$1" --arg sid "$2" --arg cwd "$3" '{pid: $pid, sessionId: $sid, cwd: $cwd, name: "n", status: "idle"}' \
    > "$TERM_FAKE_DIR/profiles/work/sessions/$1.json"
}
TK="$W1/kidwork"; TT="$W1/topwork"; mkdir -p "$TK" "$TT"
printf '%s\n' repo=test/kid > "$TK/home.config"; printf '%s\n' repo=test/home > "$TT/home.config"
SK="abcdefab-cdef-4abc-8def-abcdefabcd11"; ST="abcdefab-cdef-4abc-8def-abcdefabcd12"
reset "${GKEYS[@]}" term.order=tree term.freeze.hard_grace=1 launch.profile_flag=-p
hand_tab ttyz1 811 "$TK" w5; sess_file 811 "$SK" "$TK"
hand_tab ttyz2 812 "$TT" w6; sess_file 812 "$ST" "$TT"
ts freeze --all --hard >/dev/null 2>&1
: > "$TERM_FAKE_DIR/profiles/work/projects/p/$SK.jsonl"; : > "$TERM_FAKE_DIR/profiles/work/projects/p/$ST.jsonl"
out=$(ts thaw latest 2>&1)
check "thaw: both come back" [ "$(printf '%s\n' "$out" | grep -c '^REOPENED')" = 2 ]
check "thaw: the home above first (tree order)" [ "$(printf '%s\n' "$out" | awk '/^REOPENED/ { print $2; exit }')" = "$ST" ]
tk=$(printf '%s\n' "$out" | awk -v s="$SK" '$1 == "REOPENED" && $2 == s { print $3 }'); tt=$(printf '%s\n' "$out" | awk -v s="$ST" '$1 == "REOPENED" && $2 == s { print $3 }')
check "thaw: as panes of one grid of their group" [ "$(itab_of "$tk")" = "$(itab_of "$tt")" ]
check "thaw: the window's tabs are sorted once, at the end" [ "$(grep -c '^order ' "$TERM_FAKE_DIR/layout")" = 1 ]

echo "layout: $PASS passed, $FAIL failed"
[ "$FAIL" = 0 ]
