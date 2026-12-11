#!/usr/bin/env bash
# Runs every test of the home scripts. No network: gh is the stub in tests/stubs.
# Each rule has a fixture that must pass and one that must fail. Fake personal
# values are assembled at run time and never stored in a file.
#   scripts/tests/run.sh            all tests
#   scripts/tests/run.sh <name>...  only the named groups
set -u
SRC=$(cd "$(dirname "$0")/../.." && pwd -P)
T=$(mktemp -d "${TMPDIR:-/tmp}/home-tests.XXXXXX")
trap 'rm -rf "$T"' EXIT
PASS=0; FAILN=0
ok() { PASS=$((PASS + 1)); }
bad() { FAILN=$((FAILN + 1)); echo "FAIL: $*"; }
expect() { # expect <description> <expected-exit> <cmd...>
  local d=$1 want=$2; shift 2
  "$@" >"$T/out" 2>&1; local got=$?
  if [ "$got" = "$want" ]; then ok; else bad "$d (exit $got, want $want)"; sed -n '1,8p' "$T/out" | sed 's/^/    /'; fi
}
SELECTED="$*"
sel() { [ -z "$SELECTED" ] && return 0; local g; for g in $SELECTED; do [ "$g" = "$1" ] && return 0; done; return 1; }

# Fake values (assembled, never stored).
CARD="4111""1111""1111""1111"
PHONE="+44 20""79 46 0""958"
IBAN="GB82WEST""12345698765432"
DOC="passport AB12""3456"
LUHNID="00005498-0000""-4000-8000-""00000ed31993"   # a session id whose digits pass the card check

# A scratch home: a copy of the scripts plus a config, in its own git repo.
mkhome() { # mkhome <dir> [repo]
  mkdir -p "$1"; cp -R "$SRC/scripts" "$1/"; cp "$SRC/base.manifest" "$1/" 2>/dev/null
  ( cd "$1" && git init -q -b main && printf '.local/\nscratch/\n' > .gitignore && mkdir -p .local )
  printf 'repo=%s\nlabels.needs_owner=needs-test\n' "${2:-test/home}" > "$1/home.config"
}
export PATH="$SRC/scripts/tests/stubs:$PATH" GH_STUB_DIR="$T/ghstore" HOME_LOG_SETTLE=0
unset CLAUDE_CODE_SESSION_ID CODEX_THREAD_ID GH_CONFIG_DIR
mkdir -p "$GH_STUB_DIR"

# ---------------------------------------------------------------- config
if sel config; then
  H="$T/cfg"; mkhome "$H"
  printf 'a=1\nb = two words  # comment\n# c=3\npath=~/x\nguard.extra=foo\n' >> "$H/home.config"
  printf 'a=2\nguard.extra=bar\n' > "$H/.local/config"
  r=$(HOME_ROOT=$H bash -c '. "$0"; echo "$(cfg a)|$(cfg b)|$(cfg c dflt)|$(cfg path)|$(cfg_all guard.extra | tr "\n" ,)"' "$H/scripts/lib/config")
  [ "$r" = "2|two words|dflt|$HOME/x|foo,bar," ] && ok || bad "config reader: got '$r'"
fi

# ---------------------------------------------------------------- sensitive patterns
if sel patterns; then
  SP="$SRC/scripts/lib/sensitive-patterns"
  for v in "card $CARD" "phone $PHONE" "iban $IBAN" "$DOC" "key gh""p_$(printf 'a%.0s' $(seq 36))"; do
    expect "pattern must hit: ${v%% *}" 1 sh -c 'printf "%s\n" "$1" | "$2"' _ "$v" "$SP"
  done
  for v in "https://drive.google.com/drive/folders/EXAMPLE-FOLDER-ID" "https://drive.google.com/file/d/EXAMPLE-FILE-ID/view" "task id x9y8z7 and a table row | notes/a.md | wiki/a.md |" \
           "build 4111 done in 12 steps" "sha 4b825dc642cb6eb9a060e54bf8d69288fbee4904" \
           "passport number: present in source, value hidden"; do
    expect "pattern must pass: $v" 0 sh -c 'printf "%s\n" "$1" | "$2"' _ "$v" "$SP"
  done
  printf 'secret-literal-value\n' > "$T/pv"
  expect "private literal must hit" 1 sh -c 'printf "x Secret-Literal-Value y\n" | "$1" --private "$2"' _ "$SP" "$T/pv"
  printf 'w:ab\nn:alphabeta\nr:\\p{Greek}\n' > "$T/terms"
  expect "term w: whole word must hit" 1 sh -c 'printf "the AB team\n" | "$1" --terms "$2"' _ "$SP" "$T/terms"
  expect "term w: must not hit inside a word" 0 sh -c 'printf "label tab abc\n" | "$1" --terms "$2"' _ "$SP" "$T/terms"
  expect "term n: normalised must hit" 1 sh -c 'printf "Alpha-Beta repo\n" | "$1" --terms "$2"' _ "$SP" "$T/terms"
  expect "term r: Greek must hit" 1 sh -c 'printf "\316\261\316\262\n" | "$1" --terms "$2"' _ "$SP" "$T/terms"
  printf 'f.md\tthe AB team\tfalse hit, generic\n' > "$T/allow"
  ( cd "$T" && printf 'the AB team\n' > f.md )
  expect "allow-list exact string suppresses" 0 sh -c 'cd "$3" && "$1" --terms "$2" --allow allow f.md' _ "$SP" "$T/terms" "$T"
fi

# ---------------------------------------------------------------- home-log
if sel home-log; then
  H="$T/hl"; mkhome "$H" test/hl; HL="$H/scripts/home-log"
  n=$("$HL" new --title "Task one" --body "Do the thing." --ready)
  [ "$n" = 1 ] && ok || bad "home-log new printed '$n'"
  n2=$("$HL" new --title "Task one" --body "Again." --ready 2>/dev/null)
  [ "$n2" = 1 ] && [ "$(gh api repos/test/hl/issues?state=all --jq length)" = 1 ] && ok || bad "new twice with the same title must not duplicate (got $n2)"
  "$HL" new --title "x" --body "card $CARD call $PHONE" >/dev/null 2>"$T/err"; rc=$?
  [ "$rc" = 4 ] && grep -q 'card 41\*' "$T/err" && ! grep -qF "$CARD" "$T/err" && ! grep -qF "$(printf '%s' "$PHONE" | tr -cd 0-9)" "$T/err" \
    && ok || bad "new must refuse a personal value (exit 4) and print only the masked hit (rc=$rc): $(cat "$T/err")"
  expect "start" 0 "$HL" start 1 --run-id r1
  expect "start by another run fails" 3 "$HL" start 1 --run-id r2
  expect "checkpoint with question" 0 "$HL" checkpoint 1 --run-id r1 --text "Half." --question "A or B?"
  gh api repos/test/hl/issues/1 --jq '[.labels[].name]|sort|join(",")' > "$T/l"
  [ "$(cat "$T/l")" = "needs-test,status:claimed" ] && ok || bad "labels after question: $(cat "$T/l")"
  expect "checkpoint refuses a personal value" 4 "$HL" checkpoint 1 --run-id r1 --text "card $CARD"
  expect "park" 0 "$HL" checkpoint 1 --run-id r1 --park
  [ ! -f "$H/.local/runs/1" ] && ok || bad "park must end the run"
  expect "resume parked run" 0 "$HL" start 1 --run-id r1
  gh api repos/test/hl/issues/1/comments --jq '.[0].body' | head -1 | grep -qx '<!-- home-log run=r1 state=active -->' \
    && [ "$(gh api repos/test/hl/issues/1 --jq '[.labels[].name]|sort|join(",")')" = needs-test,status:claimed ] && [ -f "$H/.local/runs/1" ] \
    && ok || bad "resume must make the run's comment active again, set status:claimed and record the run"
  expect "finish" 0 "$HL" finish 1 --run-id r1 --text "Done."
  grep -qx 'issue=1' "$H/.local/finished/r1" && grep -qx 'repo=test/hl' "$H/.local/finished/r1" && grep -Eq '^at=[0-9]+$' "$H/.local/finished/r1" \
    && ok || bad "finish must record the run's final time in .local/finished/<run> (close-signal)"
  expect "finish again: same result" 0 "$HL" finish 1 --run-id r1
  expect "finish by another run refused" 5 "$HL" finish 1 --run-id r9
  c=$(gh api repos/test/hl/issues/1/comments --jq 'length'); s=$(gh api repos/test/hl/issues/1 --jq .state)
  [ "$c" = 1 ] && [ "$s" = closed ] && ok || bad "one comment per run and closed (comments=$c state=$s)"
  # claim race: two runs at once, exactly one wins and one comment remains
  "$HL" new --title "Race" --body "r" --ready >/dev/null
  ( HOME_LOG_SETTLE=1 "$HL" start 2 --run-id ra >/dev/null 2>&1; echo $? > "$T/ra" ) &
  ( HOME_LOG_SETTLE=1 "$HL" start 2 --run-id rb >/dev/null 2>&1; echo $? > "$T/rb" ) &
  wait
  w=$(cat "$T/ra" "$T/rb" | sort | tr '\n' ' '); c=$(gh api repos/test/hl/issues/2/comments --jq 'length')
  [ "$w" = "0 3 " ] && [ "$c" = 1 ] && ok || bad "claim race: exits '$w', comments $c"
  [ "$(sed -n 's/^run=//p' "$H/.local/runs/2" 2>/dev/null)" = "$(gh api repos/test/hl/issues/2/comments --jq '.[0].body' | sed -n 's/^- run: //p')" ] && ok || bad "claim race: the winner's run file must survive"
  expect "finish by another run while a claim is active is refused" 3 "$HL" finish 2 --run-id intruder
  expect "checkpoint after finish is refused" 5 "$HL" checkpoint 1 --run-id r1 --text "late"
  expect "start on a closed issue is refused" 2 "$HL" start 1 --run-id r3
  "$HL" new --title "Identity" --body "i" --ready >/dev/null
  "$HL" start 3 --run-id stored-x >/dev/null
  expect "later verbs use the stored run, not the session id" 0 env CLAUDE_CODE_SESSION_ID=other-session "$HL" checkpoint 3 --text "ok"
  before=$(gh api repos/test/hl/issues/3/comments --jq length)
  expect "a failed comment read stops finish (exit 6)" 6 env GH_STUB_FAIL_MATCH='issues/3/comments' "$HL" finish 3 --text "x"
  [ "$(gh api repos/test/hl/issues/3/comments --jq length)" = "$before" ] && ok || bad "a failed read must not post a comment"
  "$HL" finish 3 >/dev/null
  # delegation and repair path
  "$HL" new --title "Parent" --body "p" --ready >/dev/null
  "$HL" start 4 --run-id p1 >/dev/null
  expect "delegate" 0 "$HL" checkpoint 4 --run-id p1 --delegated "test/child#7"
  gh api repos/test/hl/issues/4 --jq '[.labels[].name]|join(",")' | grep -qx 'status:delegated' && ok || bad "delegated label"
  expect "parent final by a new run" 0 "$HL" finish 4 --run-id orch --text "Child closed."
  # session-end stub
  "$HL" new --title "Dies" --body "d" --ready >/dev/null
  "$HL" start 5 --run-id sess-x >/dev/null
  "$HL" checkpoint 5 --run-id sess-x --text "Halfway there." --question "Which region?" >/dev/null
  echo '{"session_id":"sess-x","cwd":"/x"}' | "$H/scripts/hooks/session-end"
  body5=$(gh api repos/test/hl/issues/5/comments --jq '.[0].body')
  printf '%s\n' "$body5" | grep -qx 'Halfway there.' && printf '%s\n' "$body5" | grep -qx 'Session ended without a final summary.' \
    && printf '%s\n' "$body5" | grep -qx -- '- Open question for the owner: Which region?' && ok || bad "stub must keep the text and question and add the stub line"
  gh api repos/test/hl/issues/5/comments --jq '.[0].body' | head -1 | grep -q 'state=stub' && ok || bad "session-end must write a stub"
  gh api repos/test/hl/issues/5 --jq '[.labels[].name]|index("needs-summary")' | grep -qv null && ok || bad "session-end must add needs-summary"
  w0=$(grep -c '"-X"' "$GH_STUB_DIR/calls.log")
  echo '{"session_id":"other"}' | "$H/scripts/hooks/session-end"
  [ "$(grep -c '"-X"' "$GH_STUB_DIR/calls.log")" = "$w0" ] && ok || bad "session-end without a claim of this session must write nothing"
  # finish --release hands the issue back; finish --review leaves it open for review; a finished run cannot start again
  "$HL" new --title "Review and release" --body "d" --ready >/dev/null
  "$HL" start 6 --run-id rel1 >/dev/null; "$HL" checkpoint 6 --run-id rel1 --question "Keep it?" >/dev/null
  expect "finish --release" 0 "$HL" finish 6 --run-id rel1 --release "tab gone"
  gh api repos/test/hl/issues/6/comments --jq '.[0].body' | head -1 | grep -qx '<!-- home-log run=rel1 state=released -->' \
    && [ "$(gh api repos/test/hl/issues/6 --jq '[.labels[].name]|sort|join(",")')" = status:ready ] && [ "$(gh api repos/test/hl/issues/6 --jq .state)" = open ] \
    && ok || bad "finish --release must mark the comment released, drop the owner label and return the open issue to status:ready"
  "$HL" start 6 --run-id rv1 >/dev/null
  expect "finish --review" 0 "$HL" finish 6 --run-id rv1 --review --text "Ready for review."
  [ "$(gh api repos/test/hl/issues/6 --jq '[.labels[].name]|sort|join(",")')" = status:review ] && [ "$(gh api repos/test/hl/issues/6 --jq .state)" = open ] \
    && ok || bad "finish --review must leave the issue open with status:review"
  expect "a finished run starting again is refused" 5 "$HL" start 6 --run-id rv1
  # new --start: opens and claims in one call; stdout is only the number
  n7=$("$HL" new --title "One call" --body "b" --start --run-id s7 2>/dev/null); rc=$?
  [ "$rc" = 0 ] && [ "$n7" = 7 ] && ok || bad "new --start must exit 0 and print only the number (rc=$rc out='$n7')"
  [ "$(gh api repos/test/hl/issues/7 --jq '[.labels[].name]|join(",")')" = status:claimed ] && ok || bad "new --start must leave status:claimed"
  gh api repos/test/hl/issues/7/comments --jq '.[0].body' | head -1 | grep -qx '<!-- home-log run=s7 state=active -->' && ok || bad "new --start must post this run's active comment"
  [ "$(sed -n 's/^run=//p' "$H/.local/runs/7" 2>/dev/null)" = s7 ] && ok || bad "new --start must record the run file"
  n7b=$("$HL" new --title "One call" --body "b" --start 2>/dev/null); rc=$?
  [ "$rc" = 0 ] && [ "$n7b" = 7 ] && [ "$(gh api repos/test/hl/issues/7/comments --jq length)" = 1 ] && ok || bad "new --start again (stored run) must reuse the issue and the comment (rc=$rc out='$n7b')"
  n7c=$("$HL" new --title "One call" --body "b" --start --run-id intruder 2>/dev/null); rc=$?
  [ "$rc" = 3 ] && [ "$n7c" = 7 ] && [ "$(gh api repos/test/hl/issues/7/comments --jq length)" = 1 ] && ok || bad "new --start on an issue another run holds must print the number and exit 3 (rc=$rc out='$n7c')"
  echo '{"session_id":"s7","cwd":"/x"}' | "$H/scripts/hooks/session-end"
  gh api repos/test/hl/issues/7/comments --jq '.[0].body' | head -1 | grep -q 'state=stub' && ok || bad "a forgotten finish after new --start must become a stub"
  expect "new --start refuses --ready" 2 "$HL" new --title "x2" --body "b" --start --ready
  expect "new --start refuses --status" 2 "$HL" new --title "x2" --body "b" --start --status inbox
  expect "new --start refuses the dreams label" 2 "$HL" new --title "x2" --body "b" --start --label dreams
  expect "start refuses --start" 2 "$HL" start 7 --start
  "$HL" new --title "Plain new" --body "b" >/dev/null
  [ "$(gh api repos/test/hl/issues/8/comments --jq length)" = 0 ] && [ "$(gh api repos/test/hl/issues/8 --jq '[.labels[].name]|join(",")')" = status:inbox ] && [ ! -f "$H/.local/runs/8" ] \
    && ok || bad "plain new must stay status:inbox with no comment and no run file"
  # checkpoint --handed: the parent records the hand-off without a claim; the worker's start still claims
  "$HL" new --title "Handed" --body "b" --ready >/dev/null
  expect "checkpoint without a claim still refused" 2 "$HL" checkpoint 9 --run-id par --text "x"
  expect "checkpoint --handed with no claim" 0 "$HL" checkpoint 9 --run-id par --handed $LUHNID --text "Handed to a worker."
  b9=$(gh api repos/test/hl/issues/9/comments --jq '.[0].body')
  printf '%s\n' "$b9" | head -1 | grep -qx '<!-- home-log run=par state=delegated -->' && printf '%s\n' "$b9" | grep -qx -- "- handed: $LUHNID" \
    && ! printf '%s\n' "$b9" | grep -q '^- delegated:' && ok || bad "--handed must write a delegated comment with the id in its own field: $b9"
  [ "$(gh api repos/test/hl/issues/9 --jq '[.labels[].name]|join(",")')" = status:ready ] && [ ! -f "$H/.local/runs/9" ] && ok || bad "--handed must change no label and record no run"
  expect "checkpoint --handed again: same comment" 0 "$HL" checkpoint 9 --run-id par --handed sess-w1
  [ "$(gh api repos/test/hl/issues/9/comments --jq length)" = 1 ] && ok || bad "--handed twice must keep one comment of the run"
  expect "the worker's start after --handed" 0 "$HL" start 9 --run-id worker1
  expect "the worker's finish after --handed" 0 "$HL" finish 9 --run-id worker1 --text "Done."
  expect "checkpoint --handed after the run ended refused" 5 "$HL" checkpoint 4 --run-id orch --handed sess-z
  expect "--handed refuses a bad id" 2 "$HL" checkpoint 9 --run-id par --handed "a b"
  expect "--handed refuses --park" 2 "$HL" checkpoint 9 --run-id par --handed sess-w1 --park
  expect "--handed refuses --delegated" 2 "$HL" checkpoint 9 --run-id par --handed sess-w1 --delegated "test/child#1"
  expect "--handed belongs to checkpoint" 2 "$HL" finish 9 --run-id par --handed sess-w1
  # Codex's id wins over inherited Claude variables (a Codex run started from a Claude session)
  n10=$(env CLAUDECODE=1 CLAUDE_CODE_SESSION_ID=claude-id CODEX_THREAD_ID=codex-id "$HL" new --title "From codex" --body b --start 2>/dev/null)
  b10=$(gh api repos/test/hl/issues/10/comments --jq '.[0].body')
  [ "$n10" = 10 ] && [ "$(sed -n 's/^run=//p' "$H/.local/runs/10")" = codex-id ] && printf '%s\n' "$b10" | grep -q '^- runner: .* · codex · ' \
    && printf '%s\n' "$b10" | grep -q 'codex resume codex-id' && ok || bad "CODEX_THREAD_ID must win run id and surface over Claude variables: $b10"
  n11=$(env CLAUDECODE=1 CLAUDE_CODE_SESSION_ID=claude-id "$HL" new --title "From claude" --body b --start 2>/dev/null)
  [ "$(sed -n 's/^run=//p' "$H/.local/runs/11")" = claude-id ] && gh api repos/test/hl/issues/11/comments --jq '.[0].body' | grep -q '^- runner: .* · claude-code · ' \
    && ok || bad "without CODEX_THREAD_ID the Claude session id and surface stay"
  # session-end --surface codex returns at once with a slow gh; the stub still lands
  mkdir -p "$T/slowbin"; printf '#!/bin/sh\nsleep 2\nexec "%s/scripts/tests/stubs/gh" "$@"\n' "$SRC" > "$T/slowbin/gh"; chmod +x "$T/slowbin/gh"
  ms() { perl -MTime::HiRes=time -e 'printf "%d\n", time * 1000'; }
  "$HL" new --title "Codex ends" --body b --start --run-id cx-12 >/dev/null 2>&1
  t0=$(ms); out=$(echo '{"session_id":"cx-12","cwd":"/x","hook_event_name":"SessionEnd"}' | PATH="$T/slowbin:$PATH" "$H/scripts/hooks/session-end" --surface codex 2>&1); t1=$(ms)
  [ $((t1 - t0)) -lt 1500 ] && [ -z "$out" ] && ok || bad "session-end --surface codex must return at once ($((t1 - t0)) ms, output '$out')"
  i=0; until gh api repos/test/hl/issues/12/comments --jq '.[0].body' | head -1 | grep -q 'state=stub' || [ $i -ge 30 ]; do sleep 1; i=$((i + 1)); done
  gh api repos/test/hl/issues/12/comments --jq '.[0].body' | grep -q 'cd /x && codex resume cx-12' && ok || bad "the detached session-end must still write the codex stub"
  "$HL" new --title "Claude ends" --body b --start --run-id cl-13 >/dev/null 2>&1
  t0=$(ms); echo '{"session_id":"cl-13","cwd":"/x"}' | PATH="$T/slowbin:$PATH" "$H/scripts/hooks/session-end" >/dev/null 2>&1; t1=$(ms)
  [ $((t1 - t0)) -ge 2000 ] && gh api repos/test/hl/issues/13/comments --jq '.[0].body' | grep -q 'claude --resume cl-13' \
    && ok || bad "session-end without --surface stays in the foreground and writes a claude resume command ($((t1 - t0)) ms)"
  # session-end --surface claude: never "codex resume" for the Claude session; a claim stored under CODEX_THREAD_ID is still found
  grep -q 'session-end --surface claude"' "$SRC/templates/settings.json" && ok || bad "Claude's SessionEnd hook must call session-end --surface claude"
  "$HL" new --title "Claude in codex shell" --body b --start --run-id cs-14 >/dev/null 2>&1
  echo '{"session_id":"cs-14","cwd":"/x"}' | env CODEX_THREAD_ID=th-x "$H/scripts/hooks/session-end" --surface claude
  gh api repos/test/hl/issues/14/comments --jq '.[0].body' | grep -q 'cd /x && claude --resume cs-14' && ok || bad "--surface claude must write claude --resume even with CODEX_THREAD_ID set"
  "$HL" new --title "Stored as codex" --body b --start --run-id th-15 >/dev/null 2>&1
  echo '{"session_id":"cs-other","cwd":"/x"}' | env CODEX_THREAD_ID=th-15 "$H/scripts/hooks/session-end" --surface claude
  gh api repos/test/hl/issues/15/comments --jq '.[0].body' | grep -q 'cd /x && codex resume th-15' && ok || bad "a claim stored under CODEX_THREAD_ID must be found and resumed with codex resume"
  "$HL" new --title "Not mine" --body b --start --run-id other-16 >/dev/null 2>&1
  echo '{"session_id":"cs-other","cwd":"/x"}' | env CODEX_THREAD_ID=th-15 "$H/scripts/hooks/session-end" --surface claude
  gh api repos/test/hl/issues/16/comments --jq '.[0].body' | head -1 | grep -q 'state=active' && ok || bad "a claim of another run must stay active"
  "$HL" new --title "Dies in codex" --body b --start --run-id codex-x >/dev/null 2>&1
  echo '{}' | env -u CLAUDE_CODE_SESSION_ID CODEX_THREAD_ID=codex-x "$H/scripts/hooks/session-end"
  gh api repos/test/hl/issues/17/comments --jq '.[0].body' | grep -q 'codex resume codex-x' && ok || bad "session-end with only CODEX_THREAD_ID (no session id, no surface) must write a codex resume command"
fi

# ---------------------------------------------------------------- close-signal (the read answer closes a finished tab)
if sel close-signal; then
  H="$T/cs"; mkhome "$H"; CS="$H/scripts/hooks/close-signal"; D="$H/.local/close"
  # term.sh is replaced by a recorder: the hook's detached closer only writes its arguments
  printf '#!/bin/bash\nprintf "%%s\\n" "$*" >> "%s/closer.calls"\n' "$H" > "$H/scripts/term/term.sh"; chmod +x "$H/scripts/term/term.sh"
  S1=11111111-2222-4333-8444-555555555555
  ask() { jq -cn --arg s "$S1" --arg a "$1" --arg n "${2:-}" '{hook_event_name: "PostToolUse", session_id: $s, tool_name: "AskUserQuestion",
    tool_input: {questions: [{question: "Q"}], answers: {Q: $a}}, tool_response: {answers: {Q: $a}, annotations: (if $n == "" then {} else {Q: {notes: $n}} end)}}' | "$CS"; }
  prompt() { jq -cn --arg s "$S1" --arg p "$1" '{hook_event_name: "UserPromptSubmit", session_id: $s, prompt: $p}' | "$CS"; }
  stop() { jq -cn --arg s "$S1" --argjson b "${1:-[]}" '{hook_event_name: "Stop", session_id: $s, background_tasks: $b, session_crons: []}' | "$CS"; }
  fin_at() { mkdir -p "$H/.local/finished"; printf 'repo=test/home\nissue=5\nat=%s\n' "$1" > "$H/.local/finished/$S1"; }
  printf 'lang.owner=uk\n' >> "$H/home.config"
  HOME_ROOT=$H ask "Прочитав"; [ ! -f "$D/$S1.read" ] && ok || bad "close-signal: a read answer before the run's final record must not mark"
  fin_at "$(date +%s)"
  HOME_ROOT=$H ask "Прочитав, сам не переглядаю"; [ ! -f "$D/$S1.read" ] && ok || bad "close-signal: a longer label is not the read word"
  HOME_ROOT=$H ask "Прочитав" "one more thing"; [ ! -f "$D/$S1.read" ] && ok || bad "close-signal: a read answer with a note must not mark"
  HOME_ROOT=$H ask "Прочитав"; [ -f "$D/$S1.read" ] && ok || bad "close-signal: the read word after the final record must mark"
  HOME_ROOT=$H prompt "and one more task"; [ ! -f "$D/$S1.read" ] && [ -f "$D/$S1.prompt" ] && ok || bad "close-signal: a new prompt must drop the mark"
  fin_at 1; HOME_ROOT=$H prompt "Прочитав"; [ ! -f "$D/$S1.read" ] && ok || bad "close-signal: a final record older than the last prompt must not mark"
  fin_at "$(date +%s)"; HOME_ROOT=$H prompt "  Прочитав "; [ -f "$D/$S1.read" ] && ok || bad "close-signal: the typed read word (Codex) must mark"
  HOME_ROOT=$H stop '[{"id":"b1"}]'; [ ! -f "$D/$S1.read" ] && [ ! -f "$H/closer.calls" ] && ok || bad "close-signal: a turn with background work must use up the mark and start no closer"
  # a passive artifact monitor does not keep the tab (term.close.pass_work); any other task or a cron does (home#213)
  last_log() { tail -1 "$D/log.jsonl" | jq -r .result; }
  MON='{"type":"monitor","description":"live updates for artifact https://claude.ai/artifact/x"}'
  HOME_ROOT=$H prompt "Прочитав"; HOME_ROOT=$H stop "[$MON]"
  case "$(last_log)" in "turn ended with"*) bad "close-signal: a passive artifact monitor must not keep the tab: $(last_log)" ;; *) ok ;; esac
  HOME_ROOT=$H prompt "Прочитав"; HOME_ROOT=$H stop "[$MON,{\"type\":\"shell\",\"description\":\"npm run dev\"}]"
  case "$(last_log)" in "turn ended with 1 background"*"shell · npm run dev"*) ok ;; *) bad "close-signal: a shell beside the monitor must keep the tab: $(last_log)" ;; esac
  HOME_ROOT=$H prompt "Прочитав"; HOME_ROOT=$H stop '[{"type":"monitor","description":"tail the deploy log"}]'
  case "$(last_log)" in "turn ended with 1 background"*) ok ;; *) bad "close-signal: another monitor must keep the tab: $(last_log)" ;; esac
  HOME_ROOT=$H prompt "Прочитав"
  jq -cn --arg s "$S1" --argjson m "$MON" '{hook_event_name: "Stop", session_id: $s, background_tasks: [$m], session_crons: [{id: "c1", cron: "7 * * * *", prompt: "watch"}]}' | HOME_ROOT=$H "$CS"
  case "$(last_log)" in "turn ended with 1 background"*"scheduled task · 7 * * * * · watch"*) ok ;; *) bad "close-signal: a cron must keep the tab: $(last_log)" ;; esac
  printf 'term.close.pass_work=[\n' >> "$H/home.config"; HOME_ROOT=$H prompt "Прочитав"; HOME_ROOT=$H stop "[$MON]"
  case "$(last_log)" in "turn ended with 1 background"*) ok ;; *) bad "close-signal: an invalid pass_work must let nothing pass: $(last_log)" ;; esac
  sed -i.bak '/^term.close.pass_work=/d' "$H/home.config"; rm -f "$H/home.config.bak"
  sleep 1; rm -f "$H/closer.calls"   # the monitor case may have started a closer (when a session runs above the tests)
  HOME_ROOT=$H prompt "Прочитав"; HOME_ROOT=$H stop; sleep 1
  [ ! -f "$D/$S1.read" ] && ok || bad "close-signal: Stop must use up the mark"
  grep -c . "$D/log.jsonl" >/dev/null && ok || bad "close-signal: decisions go to the log"
  HOME_ROOT=$H stop; sleep 1; [ "$(grep -c . "$H/closer.calls" 2>/dev/null || echo 0)" -le 1 ] && ok || bad "close-signal: a second Stop without a new mark must start no closer"
  printf 'term.close_on_read=off\n' >> "$H/home.config"; rm -f "$D/$S1.read"
  HOME_ROOT=$H prompt "Прочитав"; [ ! -f "$D/$S1.read" ] && ok || bad "close-signal: off must do nothing"
  printf '{"hook_event_name":"Stop","session_id":"../../x"}' | HOME_ROOT=$H "$CS"; [ $? = 0 ] && ok || bad "close-signal: a bad session id must exit 0 and do nothing"
fi

# ---------------------------------------------------------------- sweep
if sel sweep; then
  H="$T/sw"; mkhome "$H" test/sw; HL="$H/scripts/home-log"
  "$HL" new --title "closed by hand" --body "x" --ready >/dev/null
  gh api -X PATCH repos/test/sw/issues/1 -f state=closed >/dev/null
  "$HL" new --title "finished" --body "x" --ready >/dev/null
  "$HL" start 2 --run-id a >/dev/null; "$HL" finish 2 --run-id a --text ok >/dev/null
  out=$(cd "$H" && scripts/home-sweep)
  printf '%s\n' "$out" | grep -qx 'SWEEP closed-no-final test/sw#1' && ok || bad "sweep must report #1: $out"
  printf '%s\n' "$out" | grep -q '#2' && bad "sweep must not report a finished issue" || ok
  out2=$(cd "$H" && scripts/home-sweep)
  [ "$out" = "$out2" ] && ok || bad "sweep must be repeatable"
  now=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  jq -n --arg m "$now" '[{number: 40, merged_at: $m, body: "Tidy up\n\nCloses #2 and also #1"}]' > "$GH_STUB_DIR/test__sw/pulls.json"
  out3=$(cd "$H" && scripts/home-sweep)
  printf '%s\n' "$out3" | grep -qx 'SWEEP pr-no-final test/sw#1 named by pull request #40' && ok || bad "sweep must find #n past the first line of a PR body: $out3"
  printf '%s\n' "$out3" | grep -q 'pr-no-final test/sw#2' && bad "sweep must not report a PR-named finished issue" || ok
  rm -f "$GH_STUB_DIR/test__sw/pulls.json"
  # An older hand-off (status:delegated here, the work in another home's issue) is still reported when that issue closes.
  "$HL" new --title "older hand-off" --body "x" --ready >/dev/null
  "$HL" start 3 --run-id d1 >/dev/null; "$HL" checkpoint 3 --run-id d1 --delegated "test/kid#1" >/dev/null
  gh api -X POST repos/test/kid/issues -f title=work -f body=x >/dev/null
  out4=$(cd "$H" && scripts/home-sweep)
  printf '%s\n' "$out4" | grep -q 'delegated-child-closed' && bad "sweep must not report an older hand-off whose issue is open: $out4" || ok
  gh api -X PATCH repos/test/kid/issues/1 -f state=closed >/dev/null
  out4=$(cd "$H" && scripts/home-sweep)
  printf '%s\n' "$out4" | grep -qx 'SWEEP delegated-child-closed test/sw#3 child test/kid#1' && ok || bad "sweep must report an older hand-off whose issue closed: $out4"
  # session-start: base-ahead and drift always show, then at most 12 other lines; limits line shows the verdict.
  H="$T/ss"; mkhome "$H" test/ss
  { for i in $(seq 1 15); do echo "SWEEP stale-claim test/ss#$i silent for 9h"; done
    echo "SWEEP base-ahead test/ss base/main is 3 commits ahead"; echo "SWEEP drift test/ss scripts/"; } > "$T/sweep-lines"
  printf '#!/bin/sh\ncat "%s"\n' "$T/sweep-lines" > "$H/scripts/home-sweep"; chmod +x "$H/scripts/home-sweep"
  ss=$(echo '{}' | "$H/scripts/hooks/session-start")
  printf '%s\n' "$ss" | grep -qx 'SWEEP base-ahead test/ss base/main is 3 commits ahead' && ok || bad "session-start must show base-ahead past 12 lines: $ss"
  printf '%s\n' "$ss" | grep -qx 'SWEEP drift test/ss scripts/' && ok || bad "session-start must show drift past 12 lines"
  [ "$(printf '%s\n' "$ss" | grep -c '^SWEEP stale-claim')" = 12 ] && ok || bad "session-start must cap other sweep lines at 12"
  printf '%s\n' "$ss" | grep -qx 'limits: none (ok)' && ok || bad "session-start limits line must show the verdict: $ss"
  mkdir -p "$T/nohome/scripts" && cp -R "$SRC/scripts/." "$T/nohome/scripts/"
  expect "sweep exits 0 without home.config" 0 "$T/nohome/scripts/home-sweep"
fi

# ---------------------------------------------------------------- due TODOs
if sel due; then
  H="$T/due"; mkhome "$H" test/due; HL="$H/scripts/home-log"; HD="$H/scripts/home-due"
  export HOME_DUE_TODAY=2026-12-09
  expect "--due refuses a non-date" 2 "$HL" new --title x --body y --due tomorrow
  expect "--due refuses an impossible date" 2 "$HL" new --title x --body y --due 2026-02-30
  expect "--due belongs to new" 2 "$HL" checkpoint 1 --due 2026-12-10
  n1=$("$HL" new --title "later" --body "words" --label todo --due 2026-12-20)
  b=$(gh api repos/test/due/issues/$n1 --jq .body)
  [ "$(printf '%s\n' "$b" | head -1)" = "Due: 2026-12-20" ] && ok || bad "--due must write the Due line first: $b"
  printf '%s\n' "$b" | grep -qx words && ok || bad "--due must keep the body"
  gh api repos/test/due/issues/$n1 --jq '.labels[].name' | grep -qx status:inbox && ok || bad "a future --due must open status:inbox"
  n2=$("$HL" new --title "today" --body "w" --label todo --due 2026-12-09)
  gh api repos/test/due/issues/$n2 --jq '.labels[].name' | grep -qx status:ready && ok || bad "a --due of today must open status:ready"
  n3=$("$HL" new --title "no date" --body "w" --label todo)
  # Captures written outside home-log: a past date in bold, no status label, a bad date.
  n4=$(gh api -X POST repos/test/due/issues -f title="from chat" -f "body=**Due:** 2026-12-01
note" -f 'labels[]=todo' --jq .number)
  n5=$(gh api -X POST repos/test/due/issues -f title="bad date" -f "body=Due: next week" -f 'labels[]=todo' -f 'labels[]=status:inbox' --jq .number)
  n6=$(gh api -X POST repos/test/due/issues -f title="plain issue" -f "body=Due to the outage, nothing." -f 'labels[]=status:inbox' --jq .number)
  "$HL" new --title "dated task" --body "Due: 2026-12-02" >/dev/null   # no todo label, a date in the past: still due
  n8=$(gh api -X POST repos/test/due/issues -f title="claimed" -f "body=Due: 2026-12-01" -f 'labels[]=todo' -f 'labels[]=status:claimed' --jq .number)
  out=$("$HD"); rc=$?
  [ "$rc" = 0 ] && ok || bad "home-due must exit 0: $rc"
  printf '%s\n' "$out" | grep -qx "TODO-NO-STATUS test/due#$n4 from chat" && ok || bad "home-due must report a todo without status: $out"
  printf '%s\n' "$out" | grep -q "^TODO-BAD-DATE test/due#$n5 " && ok || bad "home-due must report a bad date: $out"
  printf '%s\n' "$out" | grep -q "#$n6 " && bad "home-due must not read 'Due to' as a date: $out" || ok
  printf '%s\n' "$out" | grep -qx "DUE test/due#7 2026-12-02 dated task" && ok || bad "home-due must report a dated inbox issue: $out"
  printf '%s\n' "$out" | grep -qE "#($n1|$n2|$n3|$n8) " && bad "home-due must skip future, ready, undated and claimed issues: $out" || ok
  gh api repos/test/due/issues/7 --jq '.labels[].name' | grep -qx status:inbox && ok || bad "home-due without --apply must change nothing"
  out=$("$HD" --apply)
  printf '%s\n' "$out" | grep -qx "DUE test/due#$n4 2026-12-01 from chat -> status:ready" && ok || bad "--apply must move a past-dated capture with no status: $out"
  printf '%s\n' "$out" | grep -qx "DUE test/due#7 2026-12-02 dated task -> status:ready" && ok || bad "--apply must move a due inbox issue: $out"
  [ "$(gh api repos/test/due/issues/7 --jq '[.labels[].name | select(startswith("status:"))] | join(",")')" = status:ready ] && ok || bad "--apply must leave exactly status:ready"
  out2=$("$HD" --apply)
  printf '%s\n' "$out2" | grep -q '^DUE\|^TODO-NO-STATUS' && bad "a second --apply must move nothing: $out2" || ok
  HOME_DUE_TODAY=2026-12-20 "$HD" | grep -qx "DUE test/due#$n1 2026-12-20 later" && ok || bad "a TODO must be due on its date"
  n9=$(gh api -X POST repos/test/due/issues -f title="future capture" -f "body=Due: 2027-01-05" -f 'labels[]=todo' --jq .number)
  "$HD" --apply >/dev/null
  gh api repos/test/due/issues/$n9 --jq '.labels[].name' | grep -qx status:inbox && ok || bad "--apply must give a future capture status:inbox"
  # A claim made after the list was read is never undone: the move re-reads the issue first.
  n10=$("$HL" new --title "raced" --body "w" --label todo --due 2026-12-30)
  printf '#!/bin/sh\nfor a in "$@"; do case "$a" in *"issues/%s") [ -f "%s/raced" ] || { touch "%s/raced"; "%s" start %s --run-id racer >/dev/null 2>&1; } ;; esac; done\nexec "%s" "$@"\n' \
    "$n10" "$T" "$T" "$HL" "$n10" "$SRC/scripts/tests/stubs/gh" > "$T/ghrace"; mkdir -p "$T/racebin"; mv "$T/ghrace" "$T/racebin/gh"; chmod +x "$T/racebin/gh"
  out=$(HOME_DUE_TODAY=2026-12-30 PATH="$T/racebin:$PATH" "$HD" --apply)
  [ "$(gh api repos/test/due/issues/$n10 --jq '[.labels[].name | select(startswith("status:"))] | join(",")')" = status:claimed ] && ok || bad "home-due must not undo a claim made after its list: $out"
  printf '%s\n' "$out" | grep -q "#$n10 " && bad "home-due must not report a move it skipped: $out" || ok
  GH_STUB_FAIL_MATCH='issues\?state=open' expect "home-due exits 6 when GitHub fails" 6 "$HD"
  unset HOME_DUE_TODAY
fi

# ---------------------------------------------------------------- combined status
if sel status; then
  P="$T/st-par"; K="$T/st-kid"; mkhome "$P" test/stpar; mkhome "$K" test/stkid
  printf 'labels.needs_owner=kid-q\n' >> "$K/home.config"
  { printf 'homes.kid.repo=test/stkid\nhomes.kid.path=%s\nhomes.kid.role=child\n' "$K"
    printf 'homes.mom.repo=test/stmom\nhomes.mom.role=parent\nhomes.pal.repo=test/stpal\nhomes.pal.role=peer\n'; } >> "$P/home.config"
  mk() { gh api -X POST "repos/$1/issues" -f "title=$2" -f body=x $(shift 2; for l in "$@"; do printf -- '-f labels[]=%s ' "$l"; done) >/dev/null; }
  mk test/stpar "Plan the week" status:ready
  mk test/stkid "Pick a supplier" status:parked kid-q
  mk test/stkid "Fix the build" status:claimed
  mk test/stkid "Night summary" dreams
  mk test/stkid "Freeze f1" status:parked
  mk test/stmom "Parent work" status:claimed
  python3 -c 'import time; time.sleep(60)' status-live-marker & LIVE=$!
  jq -n --arg p "$LIVE" '[
    {session_id: "s-live", tty: "/dev/ttys101", pid: ($p|tonumber), match: "status-live-marker", issue: 2, role: "worker", closed: null},
    {session_id: "s-lost", tty: "/dev/ttys102", pid: 2147483646, match: "s-lost", issue: 3, role: "orchestrator", closed: null},
    {session_id: "s-new", tty: null, pid: null, match: "s-new", issue: null, role: "worker", closed: null},
    {session_id: "s-gone", tty: null, pid: null, match: "s-gone", issue: 5, role: "worker", closed: null, lost: "2026-01-01T00:00:00Z", lost_tty: "ttys105"},
    {session_id: "s-done", tty: "/dev/ttys104", pid: 1, match: "s-done", issue: 9, role: "worker", closed: "2026-01-01T00:00:00Z"}]' > "$K/.local/registry.json"
  before=$(wc -l < "$GH_STUB_DIR/calls.log")
  out=$("$P/scripts/home-status" --all); rc=$?
  [ "$rc" = 0 ] && ok || bad "home-status --all must exit 0 (got $rc)"
  exp="== this test/stpar (this home)
ready #1 Plan the week
sessions: none open
== kid test/stkid (child)
question #1 Pick a supplier
claimed #2 Fix the build
frozen #4 Freeze f1
session live ttys101 s-live #2 worker
session stopped? ttys102 s-lost #3 orchestrator
session starting - s-new #- worker
session lost ttys105 s-gone #5 worker
== pal test/stpal (peer)
issues: none open
sessions: unknown (no local path (homes.pal.path))"
  [ "$out" = "$exp" ] && ok || bad "home-status --all: got
$out"
  printf '%s\n' "$out" | grep -q 'mom\|Parent work' && bad "--all must not read a parent home" || ok
  tail -n +"$((before + 1))" "$GH_STUB_DIR/calls.log" | grep -qE '"(-X|--method)"' && bad "home-status must only read" || ok
  "$P/scripts/home-status" | grep -q '^== kid' && bad "without --all only this home is shown" || ok
  "$P/scripts/home-status" --home mom | grep -qx 'claimed #1 Parent work' && ok || bad "--home must read a named parent home"
  expect "--home with an unknown name" 2 "$P/scripts/home-status" --home nobody
  out=$(GH_STUB_FAIL_MATCH='test/stkid' "$P/scripts/home-status" --all)
  printf '%s\n' "$out" | grep -qx 'issues: cannot read test/stkid' && ok || bad "an unreadable repo must be named, not shown as empty: $out"
  kill "$LIVE" 2>/dev/null; wait "$LIVE" 2>/dev/null
  # each home is read with its own gh config, from its own folder; never with this home's
  mkdir -p "$T/ghwrap"; printf '#!/bin/sh\necho "${GH_CONFIG_DIR:-none} $PWD $*" >> "%s/ghenv.log"\nexec "%s/scripts/tests/stubs/gh" "$@"\n' "$T" "$SRC" > "$T/ghwrap/gh"; chmod +x "$T/ghwrap/gh"
  printf 'gh.config_dir=%s/gh-par\n' "$T" > "$P/.local/config"; KP=$(cd "$K" && pwd)
  : > "$T/ghenv.log"; PATH="$T/ghwrap:$PATH" GH_CONFIG_DIR="$T/gh-inherited" "$P/scripts/home-status" --all >/dev/null
  grep -q "^$T/gh-par .* repos/test/stpar/" "$T/ghenv.log" && ok || bad "this home must be read with its own gh.config_dir: $(cat "$T/ghenv.log")"
  grep -q "^none $KP .*repos/test/stkid/" "$T/ghenv.log" && ok || bad "a related home without gh.config_dir must be read from its folder with none: $(cat "$T/ghenv.log")"
  grep -q "^none .*repos/test/stpal/" "$T/ghenv.log" && ok || bad "a related home with no clone must not get this home's gh config"
  grep -q "gh-inherited\|gh-par .*repos/test/st\(kid\|pal\)/" "$T/ghenv.log" && bad "no related home may be read with this home's or the inherited gh config" || ok
  printf 'gh.config_dir=%s/gh-kid\n' "$T" > "$K/.local/config"
  : > "$T/ghenv.log"; PATH="$T/ghwrap:$PATH" "$P/scripts/home-status" --all >/dev/null
  grep -q "^$T/gh-kid $KP .*repos/test/stkid/" "$T/ghenv.log" && ok || bad "a related home's own gh.config_dir must be used: $(cat "$T/ghenv.log")"
  rm -f "$P/.local/config" "$K/.local/config"
fi

# ---------------------------------------------------------------- units (optional, off without units.dir)
if sel units; then
  U="$T/un"; mkhome "$U" test/un; UN="$U/scripts/unit"; HL="$U/scripts/home-log"; HS="$U/scripts/home-status"
  # off: no units.dir changes nothing
  expect "unit list with units off" 2 "$UN" list
  expect "unit new with units off" 2 "$UN" new shop
  expect "home-log --unit with units off" 2 "$HL" new --title "Off" --body x --unit shop
  [ "$(gh api 'repos/test/un/issues?state=all' --jq length)" = 0 ] && ok || bad "a refused --unit must open no issue"
  "$HL" new --title "Plain" --body x --ready >/dev/null
  a=$("$HS"); b=$("$HS" --by-unit)
  [ "$a" = "$b" ] && [ "$a" = "== this test/un (this home)
ready #1 Plain
sessions: none open" ] && ok || bad "with no unit label --by-unit must print as without it: '$b'"
  # on
  printf 'units.dir=units\n' >> "$U/home.config"
  expect "unit list with no unit yet" 0 "$UN" list
  [ -z "$("$UN" list)" ] && ok || bad "unit list must print nothing before the first unit"
  for s in Shop -x "a/b" ".." "$(printf 'a%.0s' $(seq 46))"; do expect "unit new refuses slug '$s'" 2 "$UN" new "$s"; done
  expect "unit new refuses a slug with a newline" 2 "$UN" new "$(printf 'ok\n/../../escaped')"
  [ ! -e "$U/escaped" ] && [ ! -e "$T/escaped" ] && ok || bad "a slug with a newline must write nothing"
  expect "unit new" 0 "$UN" new shop
  expect "unit new twice" 3 "$UN" new shop
  mkdir -p "$T/tpl/notes"; printf '\nGoods we sell online.\nmore\n' > "$T/tpl/UNIT.md"; printf 'n\n' > "$T/tpl/notes/a.md"
  expect "unit new --from" 0 "$UN" new cafe --from "$T/tpl"
  [ -f "$U/units/cafe/notes/a.md" ] && cmp -s "$T/tpl/UNIT.md" "$U/units/cafe/UNIT.md" && ok || bad "--from must copy the whole folder"
  expect "--from holding the new unit" 2 "$UN" new loop --from "$U/units"
  [ ! -e "$U/units/loop" ] && ok || bad "a refused --from must make no folder"
  ln -s /etc "$T/tpl/link"; expect "--from with a link" 2 "$UN" new linked --from "$T/tpl"; rm "$T/tpl/link"
  expect "--from that is not a folder" 2 "$UN" new nofolder --from "$T/tpl/UNIT.md"
  mkdir -p "$U/units/bare"; ln -s "$T/tpl" "$U/units/linked"
  [ "$("$UN" list)" = "$(printf 'bare\t(no UNIT.md)\ncafe\tGoods we sell online.\nshop\t(no sentence yet)')" ] && ok || bad "unit list: $("$UN" list)"
  for d in /abs ../out a/../b .; do
    printf 'units.dir=%s\n' "$d" > "$U/.local/config"; expect "units.dir '$d' outside the home" 2 "$UN" list
  done
  mkdir -p "$T/outside"; ln -s "$T/outside" "$U/alias"
  for d in alias/units alias; do
    printf 'units.dir=%s\n' "$d" > "$U/.local/config"
    expect "units.dir '$d' through a link: new" 2 "$UN" new escaped
    expect "units.dir '$d' through a link: list" 2 "$UN" list
  done
  [ -z "$(ls -A "$T/outside")" ] && ok || bad "a link in units.dir must write nothing outside the home"
  rm -f "$U/.local/config" "$U/alias"
  # home-log --unit
  before=$(wc -l < "$GH_STUB_DIR/calls.log")
  n=$("$HL" new --title "Menu" --body x --ready --unit cafe)
  [ "$(gh api "repos/test/un/issues/$n" --jq '[.labels[].name]|sort|join(",")')" = "status:ready,unit:cafe" ] && ok || bad "--unit must label the issue unit:cafe"
  tail -n +"$((before + 1))" "$GH_STUB_DIR/calls.log" | grep -q '"label", "create", "unit:cafe"' && ok || bad "--unit must create a missing label"
  tail -n +"$((before + 1))" "$GH_STUB_DIR/calls.log" | grep -q -- '--force' && bad "the unit label is never created with --force" || ok
  before=$(wc -l < "$GH_STUB_DIR/calls.log")
  "$HL" new --title "Tables" --body x --unit cafe >/dev/null
  tail -n +"$((before + 1))" "$GH_STUB_DIR/calls.log" | grep -q '"label", "create"' && bad "an existing unit label must not be created again" || ok
  "$HL" new --title "Menu" --body x --unit shop >/dev/null 2>&1
  [ "$(gh api "repos/test/un/issues/$n" --jq '[.labels[].name]|sort|join(",")')" = "status:ready,unit:cafe,unit:shop" ] && ok || bad "an open issue with the same title must get the unit label"
  expect "--unit with a newline" 2 "$HL" new --title "Nope" --body x --unit "$(printf 'cafe\n/../x')"
  expect "--unit of no unit" 2 "$HL" new --title "Nope" --body x --unit nope
  expect "--unit with a link unit" 2 "$HL" new --title "Nope" --body x --unit linked
  expect "--unit for another home" 2 "$HL" new --repo test/other --title "Nope" --body x --unit cafe
  expect "--unit on start" 2 "$HL" start 1 --unit cafe
  [ "$(gh api 'repos/test/un/issues?state=all' --jq length)" = 3 ] && ok || bad "refused --unit calls must open no issue"
  # home-status --by-unit
  exp="== this test/un (this home)
-- unit cafe
ready #2 Menu
inbox #3 Tables
-- unit shop
ready #2 Menu
-- no unit
ready #1 Plain
sessions: none open"
  [ "$("$HS" --by-unit)" = "$exp" ] && ok || bad "home-status --by-unit: got
$("$HS" --by-unit)"
  "$HS" | grep -q '^-- ' && bad "without --by-unit no grouping" || ok
fi

# ---------------------------------------------------------------- voice transcript
if sel voice; then
  VC="$SRC/scripts/voice-collect"; FX="$SRC/scripts/tests/fixtures/voice-rollout.jsonl"
  FD="$SRC/scripts/tests/fixtures"
  out=$("$VC" "$FX" --since 2026-01-05T10:00:00Z 2>"$T/vc.err"); rc=$?
  exp='# Voice transcript

Source: voice-rollout.jsonl
Time (UTC): 2026-01-05 10:00:10 to 10:00:45
Owner lines: voice frames 0, voice segments 4, typed 0, opening prompt 0
Interviewer lines: voice frames 0, voice segments 6 (backchannels dropped: 2)
Delegation check: 0 texts handed to the text agent, 0 found in the voice lines, 0 not found
Turns: 6

**[10:00:10] AI** #4: First question: which shelf gets the new labels?

**[10:00:15] Me** #5: The top shelf, the one with the jars.

**[10:00:25] Me** #7: And the lable maker stays in the drawer.

**[10:00:30] AI** #8-10: Noted, I will write that down. Second question: who keeps the key?

**[10:00:40] Me** #11: Yes.

**[10:00:45] Me** #13: The neighbour keeps it.'
  [ "$rc" = 0 ] && [ "$out" = "$exp" ] && ok || bad "voice-collect transcript of segments (rc $rc):
$out"
  grep -q '^voice-collect: Owner lines: voice frames 0, voice segments 4, typed 0' "$T/vc.err" && ok || bad "the counts per source go to standard error too"
  "$VC" "$FX" 2>/dev/null | grep -qx '\*\*\[09:59:50\] Me\*\* #1: A warm-up line before the interview.' && ok || bad "without --since every segment is kept"
  "$VC" "$FX" 2>/dev/null | grep -q 'Not part of the voice transcript' && bad "an assistant text message is not a voice line" || ok
  # The frame format: frames, an opening prompt, delegations (exact, cut with "…", HTML-escaped), a tail flush, a typed turn.
  out=$("$VC" "$FD/voice-frames.jsonl" 2>/dev/null); rc=$?
  exp='# Voice transcript

Source: voice-frames.jsonl
Time (UTC): 2026-02-03 10:00:03 to 10:05:00
Owner lines: voice frames 4, voice segments 0, typed 1, opening prompt 1
Interviewer lines: voice frames 3, voice segments 0 (backchannels dropped: 1)
Delegation check: 8 texts handed to the text agent, 8 found in the voice lines, 0 not found
Turns: 6

**[10:00:03] Me (opening prompt)** #3: # Interview: the shed, 03.02 (2 items) … (66 characters; not repeated here)

**[10:00:10] AI** #4: First item: which door gets the new lock?

**[10:00:15] Me** #5-6: The back door, the one near the garden. And the old lock goes to the shed.

**[10:00:25] AI** #9: Noted. Second item: who keeps the spare key for the shed and the garage?

**[10:00:30] Me** #10-13: My sister keeps it, she lives next door and she is home most days, so she can open it for the plumber when he comes on Monday morning. Tools & paint stay in the garage.

**[10:05:00] Me (typed)** #17: One more thing I typed: the lock code is the old one.'
  [ "$rc" = 0 ] && [ "$out" = "$exp" ] && ok || bad "voice-collect transcript of frames (rc $rc):
$out"
  "$VC" "$FD/voice-frames.jsonl" 2>/dev/null | grep -q "AGENTS.md" && bad "a response_item user message (instructions) is not the owner's text" || ok
  # A mixed file: segments, frames and a typed turn in ordinal order.
  out=$("$VC" "$FD/voice-mixed.jsonl" 2>/dev/null); rc=$?
  [ "$rc" = 0 ] && printf '%s\n' "$out" | grep -q '^Owner lines: voice frames 1, voice segments 1, typed 1, opening prompt 0$' &&
    [ "$(printf '%s\n' "$out" | grep -o '^\*\*\[[^]]*\] [A-Za-z() ]*\*\* #[0-9]*' | tr '\n' '|')" = '**[10:00:01] AI** #1|**[10:00:02] Me** #2|**[10:00:03] AI** #3|**[10:00:04] Me** #4|**[10:00:05] Me (typed)** #5|' ] &&
    ok || bad "a mixed file keeps every source in ordinal order (rc $rc):
$out"
  # Must fail loudly: an unknown channel, an unknown item type, an unknown role, a broken line, owner text only in a delegation.
  out=$("$VC" "$FD/voice-unknown.jsonl" 2>"$T/vc.err"); rc=$?
  [ "$rc" = 5 ] && grep -q 'CHECK BY HAND: 2 owner texts not in the voice lines, 4 lines not read' "$T/vc.err" &&
    printf '%s\n' "$out" | grep -qx -- "- #2: unknown frame channel 'voice_summary'" &&
    printf '%s\n' "$out" | grep -qx -- "- #3: unknown realtime item type 'speech_chunk'" &&
    printf '%s\n' "$out" | grep -qx -- "- #4: voice frame with role 'narrator' and str text" &&
    printf '%s\n' "$out" | grep -qx -- "- line 5: not JSON, not read" &&
    printf '%s\n' "$out" | grep -qx -- '- \[10:00:07\] #7 (input): The fence must be ready before the party on Saturday.' &&
    printf '%s\n' "$out" | grep -qx '\*\*\[10:00:02\] Me\*\* #2-6: Blue. That is all.' &&
    ok || bad "unknown shapes must fail loudly and still print what was read (rc $rc):
$out"
  expect "voice-collect writes the transcript and exits 5 on an unknown shape" 5 "$VC" "$FD/voice-unknown.jsonl" --out "$T/novcs-unknown.md"
  grep -q '^## Lines this script could not read' "$T/novcs-unknown.md" && ok || bad "--out must hold the list of unread lines"
  # A frame that lost a word the delegation holds is not placed; an unfinished last line is not a problem.
  printf '%s\n' '{"ordinal":1,"type":"realtime_item","payload":{"type":"frame","channels":{"voice_transcript":{"role":"user","text":" The old goes to the shed and stays there all winter."}}}}' \
    '{"ordinal":2,"type":"event_msg","payload":{"type":"item_completed","item":{"type":"UserMessage","content":[{"type":"text","text":"<realtime_delegation>\n  <input>The old lock goes to the shed.</input>\n  <transcript_delta></transcript_delta>\n</realtime_delegation>"}]}}}' \
    > "$T/lost.jsonl"; printf '%s' '{"ordinal":3,"type":"realtime_item","payload":{"type":"fra' >> "$T/lost.jsonl"
  out=$("$VC" "$T/lost.jsonl" 2>/dev/null); rc=$?
  [ "$rc" = 5 ] && printf '%s\n' "$out" | grep -qx -- '- \[--:--:--\] #2 (input): The old lock goes to the shed.' &&
    ! printf '%s\n' "$out" | grep -q 'not JSON' && ok || bad "a word lost from the frames must be reported (rc $rc):
$out"
  # A broken last line that ends with its newline is a finished record: reported. A handed text that is only a cut word is placed.
  printf '%s\n' '{"ordinal":1,"type":"realtime_item","payload":{"type":"frame","channels":{"voice_transcript":{"role":"user","text":" Call the plumber."}}}}' \
    '{"ordinal":2,"type":"event_msg","payload":{"type":"item_completed","item":{"type":"UserMessage","content":[{"type":"text","text":"<realtime_delegation>\n  <input>plumb…</input>\n  <transcript_delta></transcript_delta>\n</realtime_delegation>"}]}}}' \
    '{"broken": json}' > "$T/tail.jsonl"
  out=$("$VC" "$T/tail.jsonl" 2>/dev/null); rc=$?
  [ "$rc" = 5 ] && printf '%s\n' "$out" | grep -qx -- '- line 3: not JSON, not read' &&
    printf '%s\n' "$out" | grep -q '^Delegation check: 1 texts handed to the text agent, 1 found' && ok || bad "a finished broken last line must be reported and a cut word placed (rc $rc):
$out"
  sed 's/<input>plumb…</<input>pl</' "$T/tail.jsonl" | sed '$d' > "$T/short.jsonl"
  out=$("$VC" "$T/short.jsonl" 2>/dev/null); rc=$?
  [ "$rc" = 5 ] && printf '%s\n' "$out" | grep -qx -- '- \[--:--:--\] #2 (input): pl' && ok || bad "a piece shorter than three letters alone is never placed (rc $rc):
$out"
  # A word split across segments, written with a space in the delta, is one word.
  printf '%s\n' '{"ordinal":1,"type":"realtime_item","payload":{"type":"transcript_segment","role":"user","text":" Call the plum"}}' \
    '{"ordinal":2,"type":"realtime_item","payload":{"type":"transcript_segment","role":"user","text":"ber today."}}' \
    '{"ordinal":3,"type":"event_msg","payload":{"type":"item_completed","item":{"type":"UserMessage","content":[{"type":"text","text":"<realtime_delegation>\n  <input>Call the plum ber today.</input>\n  <transcript_delta>user: Call the plum ber today.</transcript_delta>\n</realtime_delegation>"}]}}}' > "$T/split.jsonl"
  out=$("$VC" "$T/split.jsonl" 2>/dev/null); rc=$?
  [ "$rc" = 0 ] && printf '%s\n' "$out" | grep -qx '\*\*\[--:--:--\] Me\*\* #1-2: Call the plumber today.' && ok || bad "a word split across segments must be placed (rc $rc):
$out"
  # A zstd-compressed rollout reads like the plain one; a file that is neither fails with a clear message.
  if python3 -c 'import compression.zstd' 2>/dev/null || command -v zstd >/dev/null 2>&1; then
    python3 - "$FD/voice-frames.jsonl" "$T/frames.jsonl.zst" <<'PYZ' 2>/dev/null || zstd -q -f "$FD/voice-frames.jsonl" -o "$T/frames.jsonl.zst"
import sys
from compression import zstd
open(sys.argv[2], "wb").write(zstd.compress(open(sys.argv[1], "rb").read()))
PYZ
    a=$("$VC" "$FD/voice-frames.jsonl" 2>/dev/null | sed 1,4d); b=$("$VC" "$T/frames.jsonl.zst" 2>/dev/null | sed 1,4d); rc=$?
    [ "$rc" = 0 ] && [ -n "$a" ] && [ "$a" = "$b" ] && ok || bad "a .zst rollout must give the same transcript (rc $rc)"
    mkdir -p "$T/codexz/sessions/2026/01/08"; cp "$T/frames.jsonl.zst" "$T/codexz/sessions/2026/01/08/rollout-z.jsonl.zst"
    CODEX_HOME="$T/codexz" "$VC" --latest 2>/dev/null | grep -q '^Source: rollout-z.jsonl.zst$' && ok || bad "--latest must find a .zst rollout"
  else
    echo "skip: no zstd (Python 3.14+ or the zstd command) for the .zst test"
  fi
  printf '\377\376 not text\n' > "$T/bin.jsonl"
  expect "a file that is neither text nor zstd" 2 "$VC" "$T/bin.jsonl"
  grep -q 'not UTF-8 text' "$T/out" && ok || bad "a binary file must be named as such"
  # A short whole word the voice lacks is reported; a short cut piece next to the rest of the text is placed.
  mk() { printf '%s\n' "{\"ordinal\":1,\"type\":\"realtime_item\",\"payload\":{\"type\":\"frame\",\"channels\":{\"voice_transcript\":{\"role\":\"user\",\"text\":\"$1\"}}}}" \
    "{\"ordinal\":2,\"type\":\"event_msg\",\"payload\":{\"type\":\"item_completed\",\"item\":{\"type\":\"UserMessage\",\"content\":[{\"type\":\"text\",\"text\":\"<realtime_delegation>\\n  <input>$2</input>\\n  <transcript_delta></transcript_delta>\\n</realtime_delegation>\"}]}}}"; }
  mk " Paint the fence." "No, paint the fence." > "$T/neg.jsonl"
  expect "a short whole word missing from the voice (a negation) is reported" 5 "$VC" "$T/neg.jsonl"
  mk " Then we go to the next question." "en we go to the next question." > "$T/cut.jsonl"
  expect "a short end piece of the word right before is placed" 0 "$VC" "$T/cut.jsonl"
  mk " Paint the fence go" "Paint the fence. Go" > "$T/end.jsonl"
  expect "a short whole word at the end that the voice has is placed" 0 "$VC" "$T/end.jsonl"
  printf '%s\n' '{"ordinal":1,"type":"realtime_item","payload":{"type":"frame","channels":{"voice_transcript":{"role":"user","text":" Do not paint"}}}}' \
    '{"ordinal":1000,"type":"realtime_item","payload":{"type":"frame","channels":{"voice_transcript":{"role":"assistant","text":" Next?"}}}}' \
    '{"ordinal":1000,"type":"realtime_item","payload":{"type":"frame","channels":{"voice_transcript":{"role":"user","text":" the fence."}}}}' \
    '{"ordinal":1001,"type":"event_msg","payload":{"type":"item_completed","item":{"type":"UserMessage","content":[{"type":"text","text":"<realtime_delegation>\n  <input>Do not paint the fence.</input>\n  <transcript_delta></transcript_delta>\n</realtime_delegation>"}]}}}' > "$T/far.jsonl"
  expect "words far outside the handed text's window never place it" 5 "$VC" "$T/far.jsonl"
  expect "an agent's own thread has no owner text" 4 "$VC" "$FD/voice-agent-thread.jsonl"
  grep -q 'no voice line, no typed turn (the thread was opened by an agent)' "$T/out" && ok || bad "exit 4 must say what was missing"
  H="$T/vc"; mkhome "$H"
  expect "voice-collect refuses an --out tracked by git" 3 "$VC" "$FX" --out "$H/wiki/call.md"
  [ ! -e "$H/wiki/call.md" ] && ok || bad "a refused --out must write nothing"
  expect "voice-collect writes into an ignored folder" 0 "$VC" "$FX" --out "$H/.local/call.md"
  printf 'old\n' > "$H/.local/kept.md"; ( cd "$H" && git add -f .local/kept.md )
  expect "voice-collect refuses a tracked file that an ignore pattern matches" 3 "$VC" "$FX" --out "$H/.local/kept.md"
  [ "$(cat "$H/.local/kept.md")" = old ] && ok || bad "a tracked file must not be written over"
  printf '%s\n' '{"ordinal":1,"type":"realtime_item","payload":{"type":"transcript_segment","role":"assistant","text":" Si."}}' \
    '{"ordinal":2,"type":"realtime_item","payload":{"type":"transcript_segment","role":"assistant","text":" Mm-hm."}}' \
    '{"ordinal":3,"type":"realtime_item","payload":{"type":"transcript_segment","role":"user","text":" Da."}}' > "$T/bc.jsonl"
  printf 'voice.backchannels=si, DA\n' > "$H/.local/config"
  out=$(HOME_ROOT="$H" "$VC" "$T/bc.jsonl" 2>/dev/null)
  printf '%s\n' "$out" | grep -q '^Interviewer lines: voice frames 0, voice segments 2 (backchannels dropped: 1)$' &&
    printf '%s\n' "$out" | grep -qx '\*\*\[--:--:--\] AI\*\* #2: Mm-hm\.' && printf '%s\n' "$out" | grep -qx '\*\*\[--:--:--\] Me\*\* #3: Da\.' && ok || bad "voice.backchannels must replace the default list:
$out"
  rm -f "$H/.local/config"
  mkdir -p "$T/novcs"; expect "voice-collect writes outside git" 0 "$VC" "$FX" --out "$T/novcs/call.md"
  cmp -s "$T/novcs/call.md" "$H/.local/call.md" && grep -q '^Turns: 7$' "$T/novcs/call.md" && ok || bad "--out must hold the transcript"
  mkdir -p "$T/codex/sessions/2026/01/05" "$T/codex/sessions/2026/01/06"
  cp "$FX" "$T/codex/sessions/2026/01/05/rollout-a.jsonl"
  echo '{"type":"session_meta","payload":{}}' > "$T/codex/sessions/2026/01/06/rollout-b.jsonl"
  touch -t 202601050000 "$T/codex/sessions/2026/01/05/rollout-a.jsonl"
  CODEX_HOME="$T/codex" "$VC" --latest 2>/dev/null | grep -q '^Source: rollout-a.jsonl$' && ok || bad "--latest must pick the newest rollout that holds a transcript"
  expect "--latest with nothing after --since" 4 env CODEX_HOME="$T/codex" "$VC" --latest --since 2026-02-01T00:00:00Z
  mkdir -p "$T/codex/sessions/2026/01/07"; cp "$SRC/scripts/tests/fixtures/voice-frames.jsonl" "$T/codex/sessions/2026/01/07/rollout-c.jsonl"
  CODEX_HOME="$T/codex" "$VC" --latest 2>/dev/null | grep -q '^Source: rollout-c.jsonl$' && ok || bad "--latest must find a rollout with voice frames"
  expect "a file and --latest together" 2 "$VC" "$FX" --latest
  expect "a bad --since" 2 "$VC" "$FX" --since yesterday
fi

# ---------------------------------------------------------------- limits
if sel limits; then
  H="$T/lim"; mkhome "$H"
  printf '#!/bin/sh\necho "95 40 2030-01-01T00:00:00Z"\n' > "$T/reader-hi"; printf '#!/bin/sh\necho "10 20 2030-01-01T00:00:00Z"\n' > "$T/reader-lo"
  printf '#!/bin/sh\nexit 1\n' > "$T/reader-bad"; chmod +x "$T"/reader-*
  r=$("$H/scripts/limits" 2>/dev/null); [ "$r" = "ok -" ] && ok || bad "limits none: '$r'"
  printf 'limits.mode=soft\n' >> "$H/home.config"
  printf 'limits.reader=%s\n' "$T/reader-hi" > "$H/.local/config"; r=$("$H/scripts/limits" 2>/dev/null); [ "${r%% *}" = soft ] && ok || bad "soft over threshold: '$r'"
  printf 'limits.reader=%s\n' "$T/reader-lo" > "$H/.local/config"; r=$("$H/scripts/limits" 2>/dev/null); [ "${r%% *}" = ok ] && ok || bad "under threshold: '$r'"
  printf 'limits.reader=%s\n' "$T/reader-bad" > "$H/.local/config"; r=$("$H/scripts/limits" 2>/dev/null); [ "${r%% *}" = ok ] && ok || bad "broken reader must say ok: '$r'"
  printf 'limits.reader=%s\n' "$T/reader-hi" > "$H/.local/config"; printf 'mode=hard\n' > "$H/.local/limits"
  r=$("$H/scripts/limits" 2>/dev/null); [ "${r%% *}" = hard ] && ok || bad "live word wins: '$r'"
  printf 'mode=hard\nuntil=2000-01-01T00:00:00Z\n' > "$H/.local/limits"
  r=$("$H/scripts/limits" 2>/dev/null); [ "${r%% *}" = soft ] && ok || bad "a live word whose until has passed must be ignored: '$r'"
fi

# ---------------------------------------------------------------- bash guard
if sel guards; then
  H="$T/gd"; mkhome "$H"; printf 'guard.extra=docker[[:space:]]+restart\n' >> "$H/home.config"
  BG="$H/scripts/hooks/bash-guard"
  for c in 'pkill -f node' 'killall Finder' '/usr/bin/pkill x' 'bash -c "pkill x"' 'sudo -n killall x' 'xargs -I{} pkill {}' 'kill -9 $(pgrep x)' 'pgrep x | xargs kill' 'gh auth switch -u a' 'git push --force origin main' \
           'git push -f' 'gh repo delete a/b --yes' 'gh repo edit a/b --visibility public' 'gh api -X PATCH repos/a/b -f private=false' \
           'git push base main' 'docker restart web' 'kill -9 -1' 'kill 0' 'kill 1' 'kill -- -1' 'kill -TERM -4242' '/bin/kill -9 -1' 'for p in 1 2; do kill \$p; done' 'if true; then kill \$X; fi' '{ kill \$p; }' \
           'sh -c "kill -9 -1"' 'eval "kill 0"' 'true & kill 0' 'kill -0 -1' 'kill 4242 & kill -- -1'; do
    expect "bash-guard must block: $c" 2 sh -c 'jq -n --arg c "$1" "{tool_input:{command:\$c}}" | "$2"' _ "$c" "$BG"
  done
  # the same kills behind a path, "--", a variable, quotes, a backslash, a redirection, a wrapper, a keyword or two "&"
  for c in '/bin/sh -c "kill -9 -1"' "/bin/bash -lc 'kill 0'" "bash -c -- 'kill -9 -1'" 'a & b & kill 0' 'true&kill 0' 'x&y&kill 0' 'FOO=1 kill -9 -1' '"kill" -9 -1' "'kill' 0" '\kill 0' \
           'sudo -n kill -9 -1' '>/dev/null kill 0' '/usr/bin/env kill 0' 'command -p kill 0' 'if kill 0; then :; fi' 'until kill 0; do :; done' 'echo 5 | xargs -n 1 kill' 'echo 5 | xargs -I {} /bin/kill {}'; do
    expect "bash-guard must block: $c" 2 sh -c 'jq -n --arg c "$1" "{tool_input:{command:\$c}}" | "$2"' _ "$c" "$BG"
  done
  # the word in text stays allowed, as before
  for c in 'git commit -m "kill the bug"' 'grep kill file' 'man kill' 'cat notes/kill.md' 'git checkout kill-switch' 'echo "please kill 4242 now"' 'mytool --note "kill it softly"' \
           'scripts/home-log finish 3 --text "a kill of 12 processes"' 'while kill -0 4242; do sleep 1; done' 'skill 4242' './kill.sh 4242' 'python3 -c "os.kill(4242, 9)"'; do
    expect "bash-guard must allow: $c" 0 sh -c 'jq -n --arg c "$1" "{tool_input:{command:\$c}}" | "$2"' _ "$c" "$BG"
  done
  for c in 'echo kill -1' 'kill -l' 'git push origin main' 'git push --force origin feature-x' 'gh issue list' 'echo kill me' 'git push origin base-fix' 'echo a 2>&1 &'; do
    expect "bash-guard must allow: $c" 0 sh -c 'jq -n --arg c "$1" "{tool_input:{command:\$c}}" | "$2"' _ "$c" "$BG"
  done
  # Kills of exact PIDs, on real processes. The guard runs under a process whose command is the
  # agent's name: @OWN@ and @DEEP@ are started inside it, @SELF@ is that process, @FOR@ is
  # started here, outside it.
  cat > "$T/agent.sh" <<'EOS'
#!/bin/bash
# agent.sh <hook> <command>: start a child and a grandchild, run the hook on the command, pass its output and exit code on
sleep 300 & own=$!; disown
( sleep 300 & echo $! > "$0.deep"; wait ) 2>/dev/null & disown
n=0; until [ -s "$0.deep" ] || [ $n -ge 50 ]; do sleep 0.1; n=$((n + 1)); done
deep=$(cat "$0.deep"); rm -f "$0.deep"
c=${2//@OWN@/$own}; c=${c//@DEEP@/$deep}; c=${c//@SELF@/$$}
jq -n --arg c "$c" '{tool_name:"Bash",tool_input:{command:$c}}' | "$1"; rc=$?
kill "$own" "$deep" 2>/dev/null
exit $rc
EOS
  sleep 300 & FOR=$!; disown
  true & DEAD=$!; wait "$DEAD"
  kg() { # kg <allow|ask|block> <agent name> <command>: allow and block print nothing on stdout; ask prints the decision
    local out rc c=${3//@FOR@/$FOR}
    out=$(bash -c 'exec -a "$0" bash "$@"' "$2" "$T/agent.sh" "${GUARD:-$BG}" "$c" 2>"$T/err"); rc=$?
    case "$1" in
      allow) [ "$rc" = 0 ] && [ -z "$out" ] ;;
      ask) [ "$rc" = 0 ] && printf '%s' "$out" | jq -e '.hookSpecificOutput | .hookEventName == "PreToolUse" and .permissionDecision == "ask" and (.permissionDecisionReason | test("PID [0-9]+ \\("))' >/dev/null ;;
      unread) [ "$rc" = 2 ] && [ -z "$out" ] && grep -q '^bash-guard: blocked: .*cannot read.*through a file' "$T/err" ;;
      block) [ "$rc" = 2 ] && [ -z "$out" ] && grep -q '^bash-guard: blocked: ' "$T/err" ;;
    esac && ok || bad "kill guard must $1 under $2: $c (exit $rc, stdout '$out', stderr '$(head -1 "$T/err")')"
  }
  for c in 'kill @OWN@' 'kill -TERM @OWN@' 'kill -s TERM @OWN@' 'kill @OWN@ 2>&1' 'kill @OWN@ >/dev/null 2>&1' '/bin/kill @OWN@' 'kill -TERM @OWN@ @DEEP@' \
           'if true; then kill @OWN@; fi' 'bash -c "kill @OWN@"' 'true & kill @DEEP@' 'kill @OWN@ &'; do
    kg allow claude "$c"; kg allow codex "$c"
  done
  for c in 'kill @FOR@' '/bin/kill -9 @FOR@' 'kill @OWN@ @FOR@' 'sh -c "kill @FOR@"' 'echo x & kill @FOR@' 'kill @SELF@'; do
    kg ask claude "$c"; kg block codex "$c"
    GUARD="$H/scripts/hooks/codex-pre-tool" kg block claude "$c"
  done
  CODEX_THREAD_ID=t-1 kg block claude 'kill @FOR@'
  # the same kill behind a variable, a wrapper word, quotes, a backslash, a redirection, a keyword or two "&" is read as a kill
  for c in 'FOO=1 kill @FOR@' 'env FOO=1 kill @FOR@' 'command -p kill @FOR@' '\kill @FOR@' '"kill" @FOR@' '/usr/bin/env kill @FOR@' '>/dev/null kill @FOR@' 'x&y&kill @FOR@' 'if kill @FOR@; then :; fi'; do
    kg ask claude "$c"; kg block codex "$c"
  done
  for c in 'FOO=1 kill @OWN@' '"kill" @OWN@' 'if kill @OWN@; then :; fi' 'x&y&kill @OWN@'; do kg allow claude "$c"; kg allow codex "$c"; done
  # a kill the guard cannot read (another command in front, a trap, a case arm, a function body): refused on every surface, never asked, own process or not
  for c in 'timeout 5 kill @FOR@' 'nice kill -9 @FOR@' "trap 'kill @FOR@' EXIT" 'case x in x) kill @FOR@;; esac' 'f() { kill @FOR@; }; f' 'sudo -u x kill @FOR@' 'timeout 5 kill @OWN@' 'mytool --note "we kill 12 of them"' 'ls | xargs grep kill'; do
    kg unread claude "$c"; kg block codex "$c"
    GUARD="$H/scripts/hooks/codex-pre-tool" kg block claude "$c"
  done
  kg block claude 'timeout 5 kill @FOR@; gh auth switch'
  out=$(bash -c 'exec -a claude bash "$@"' _ "$T/agent.sh" "$BG" "kill $FOR" 2>/dev/null)
  printf '%s' "$out" | jq -e --arg p "PID $FOR (sleep 300)" '.hookSpecificOutput.permissionDecisionReason | contains($p)' >/dev/null && ok || bad "the ask reason must name the PID and its command: $out"
  kg block claude 'kill @FOR@; gh auth switch'; kg block claude 'kill @FOR@ && docker restart web'
  for c in 'kill -0 @FOR@' 'kill -s 0 @FOR@' 'kill -n 0 @FOR@' 'kill -0 @FOR@ && echo alive'; do kg allow claude "$c"; kg allow codex "$c"; done
  kg block claude "kill $DEAD"
  mkdir -p "$T/nops"; printf '#!/bin/sh\nexit 1\n' > "$T/nops/ps"; chmod +x "$T/nops/ps"
  PATH="$T/nops:$PATH" kg block claude 'kill @OWN@'
  # an option after a PID makes no probe: the shell stops reading options at the first PID
  for c in 'kill @FOR@ -l' 'kill @FOR@ -0' 'kill @FOR@ -s 0' 'kill -9 -l @FOR@' 'kill @OWN@ -0' 'kill @OWN@ -4242'; do kg block claude "$c"; done
  # no agent process above the hook: its parent exits at once, so the hook hangs under PID 1
  jq -n --arg c "kill $FOR" '{tool_name:"Bash",tool_input:{command:$c}}' > "$T/orph.json"; rm -f "$T/orph.rc"
  bash -c '( sleep 0.5; "$1" < "$2" > "$3" 2>&1; echo $? > "$4" ) >/dev/null 2>&1 &' _ "$BG" "$T/orph.json" "$T/orph.out" "$T/orph.rc"
  n=0; until [ -s "$T/orph.rc" ] || [ $n -ge 100 ]; do sleep 0.1; n=$((n + 1)); done
  [ "$(cat "$T/orph.rc" 2>/dev/null)" = 2 ] && grep -q 'no agent process above this hook' "$T/orph.out" && ok || bad "kill guard must refuse with no agent process above it (exit $(cat "$T/orph.rc" 2>/dev/null): $(head -1 "$T/orph.out" 2>/dev/null))"
  # The registry vouches for a PID only while its entry is open, not adopted, and its tty and match fit the live process.
  FTTY=$(ps -o tty= -p "$FOR" | tr -d ' ')
  reg() { # reg <tty> <match> [<extra fields>]
    jq -n --argjson p "$FOR" --arg t "$1" --arg m "$2" --argjson x "${3:-null}" \
      '[{session_id: "s-old", pid: 1, tty: $t, match: $m, closed: null}, ({session_id: "s-1", pid: $p, tty: $t, match: $m, closed: null} + $x)]' > "$H/.local/registry.json"; }
  reg "$FTTY" "sleep 300"; kg allow claude 'kill @FOR@'; kg allow codex 'kill @FOR@'; kg allow claude 'kill @OWN@ @FOR@'
  reg "$FTTY" "another-command"; kg ask claude 'kill @FOR@'; kg block codex 'kill @FOR@'
  reg "ttys999" "sleep 300"; kg ask claude 'kill @FOR@'
  reg "$FTTY" ""; kg ask claude 'kill @FOR@'
  reg "$FTTY" "sleep 300" '{"closed":"2030-01-01T00:00:00Z"}'; kg ask claude 'kill @FOR@'
  reg "$FTTY" "sleep 300" '{"adopted":true}'; kg ask claude 'kill @FOR@'
  for r in '[{' '{"pid":1}'; do
    printf '%s\n' "$r" > "$H/.local/registry.json"; kg block claude 'kill @FOR@'; kg allow claude 'kill @OWN@'
  done
  rm -f "$H/.local/registry.json"
  kill "$FOR"
  SG="$H/scripts/hooks/sensitive-guard"
  printf 'secret-literal-value\n' > "$H/.local/pv"; printf 'guard.private_values=%s\n' "$H/.local/pv" > "$H/.local/config"
  expect "sensitive-guard blocks a new file with a card" 2 sh -c 'jq -n --arg p "$1/wiki/new.md" --arg t "card $2" "{tool_input:{file_path:\$p,content:\$t}}" | "$3"' _ "$H" "$CARD" "$SG"
  expect "sensitive-guard blocks an edit with a phone" 2 sh -c 'jq -n --arg p "$1/a.md" --arg t "call $2" "{tool_input:{file_path:\$p,new_string:\$t}}" | "$3"' _ "$H" "$PHONE" "$SG"
  expect "sensitive-guard blocks a multi-edit with a card" 2 sh -c 'jq -n --arg p "$1/a.md" --arg t "card $2" "{tool_input:{file_path:\$p,edits:[{old_string:\"a\",new_string:\"b\"},{old_string:\"c\",new_string:\$t}]}}" | "$3"' _ "$H" "$CARD" "$SG"
  expect "sensitive-guard blocks a private literal" 2 sh -c 'jq -n --arg p "$1/a.md" "{tool_input:{file_path:\$p,content:\"x secret-literal-value\"}}" | "$2"' _ "$H" "$SG"
  expect "sensitive-guard allows a Drive link" 0 sh -c 'jq -n --arg p "$1/a.md" "{tool_input:{file_path:\$p,content:\"https://drive.google.com/drive/folders/EXAMPLE-FOLDER-ID\"}}" | "$2"' _ "$H" "$SG"
  expect "sensitive-guard skips gitignored .local" 0 sh -c 'jq -n --arg p "$1/.local/x" --arg t "card $2" "{tool_input:{file_path:\$p,content:\$t}}" | "$3"' _ "$H" "$CARD" "$SG"
  expect "sensitive-guard skips files outside the repo" 0 sh -c 'jq -n --arg p "/elsewhere/x" --arg t "card $1" "{tool_input:{file_path:\$p,content:\$t}}" | "$2"' _ "$CARD" "$SG"
  # Codex apply_patch: the captured shape (whole patch in tool_input.command, absolute paths, no file_path).
  ap() { # ap <cwd> <patch>: a Codex apply_patch payload
    jq -n --arg c "$2" --arg d "$1" '{session_id:"s-1",cwd:$d,model:"m",source:"cli",hook_event_name:"PreToolUse",tool_name:"apply_patch",tool_input:{command:$c}}'; }
  P_ADD=$(printf '*** Begin Patch\n*** Add File: %s/wiki/pay.md\n+# Payments\n+card %s\n*** End Patch' "$H" "$CARD")
  P_CLEAN=$(printf '*** Begin Patch\n*** Add File: %s/wiki/ok.md\n+# Notes\n+see https://drive.google.com/drive/folders/EXAMPLE-FOLDER-ID\n*** End Patch' "$H")
  P_UPD=$(printf '*** Begin Patch\n*** Update File: wiki/a.md\n@@\n-old line\n+call %s\n*** End Patch' "$PHONE")
  P_DEL=$(printf '*** Begin Patch\n*** Update File: wiki/a.md\n@@\n-card %s\n+removed\n*** End Patch' "$CARD")
  P_MOVE=$(printf '*** Begin Patch\n*** Update File: %s/.local/x.md\n*** Move to: %s/wiki/moved.md\n@@\n+card %s\n*** End Patch' "$H" "$H" "$CARD")
  P_TWO=$(printf '*** Begin Patch\n*** Add File: %s/.local/n.md\n+card %s\n*** Add File: %s/wiki/b.md\n+card %s\n*** End Patch' "$H" "$CARD" "$H" "$CARD")
  P_LOCAL=$(printf '*** Begin Patch\n*** Add File: %s/.local/n.md\n+card %s\n*** End Patch' "$H" "$CARD")
  printf 'card %s\n' "$CARD" > "$H/.local/secret.md"; printf 'plain notes\n' > "$H/.local/clean.md"
  P_MV0=$(printf '*** Begin Patch\n*** Update File: %s/.local/secret.md\n*** Move to: %s/wiki/s.md\n*** End Patch' "$H" "$H")
  P_MVC=$(printf '*** Begin Patch\n*** Update File: .local/secret.md\n*** Move to: wiki/s.md\n@@\n card\n*** End Patch')
  P_MVOK=$(printf '*** Begin Patch\n*** Update File: %s/.local/clean.md\n*** Move to: %s/wiki/c.md\n*** End Patch' "$H" "$H")
  P_IND=$(printf '*** Begin Patch\n  *** Add File:   %s/wiki/i.md  \n+card %s\n*** End Patch' "$H" "$CARD")
  P_INDOK=$(printf '*** Begin Patch\n  *** Add File:   %s/wiki/i.md  \n+plain notes\n*** End Patch' "$H")
  for c in ADD UPD MOVE TWO MV0 MVC IND; do
    eval "pt=\$P_$c"
    ap "$H" "$pt" > "$T/ap.json"
    expect "sensitive-guard blocks apply_patch ($c)" 2 sh -c '"$1" < "$2"' _ "$SG" "$T/ap.json"
  done
  for c in CLEAN DEL LOCAL MVOK INDOK; do
    eval "pt=\$P_$c"
    ap "$H" "$pt" > "$T/ap.json"
    expect "sensitive-guard allows apply_patch ($c)" 0 sh -c '"$1" < "$2"' _ "$SG" "$T/ap.json"
  done
  # bash-guard: the Codex exec_command shape (.tool_input.cmd, a string or a list of words)
  expect "bash-guard blocks .cmd list: gh auth switch" 2 sh -c 'jq -n "{tool_name:\"exec_command\",tool_input:{cmd:[\"gh\",\"auth\",\"switch\"]}}" | "$1"' _ "$BG"
  expect "bash-guard blocks .cmd list: bash -lc gh auth switch" 2 sh -c 'jq -n "{tool_name:\"exec_command\",tool_input:{cmd:[\"/bin/bash\",\"-lc\",\"gh auth switch -u a\"]}}" | "$1"' _ "$BG"
  expect "bash-guard blocks .cmd list: bash -e -c kill -9 -1" 2 sh -c 'jq -n "{tool_name:\"exec_command\",tool_input:{cmd:[\"bash\",\"-e\",\"-c\",\"kill -9 -1\"]}}" | "$1"' _ "$BG"
  expect "bash-guard blocks .cmd list: /bin/bash -c -- kill -9 -1" 2 sh -c 'jq -n "{tool_name:\"exec_command\",tool_input:{cmd:[\"/bin/bash\",\"-c\",\"--\",\"kill -9 -1\"]}}" | "$1"' _ "$BG"
  expect "bash-guard allows .cmd list: bash -e -c kill -0 4242" 0 sh -c 'jq -n "{tool_name:\"exec_command\",tool_input:{cmd:[\"bash\",\"-e\",\"-c\",\"kill -0 4242\"]}}" | "$1"' _ "$BG"
  expect "bash-guard allows .cmd list: bash -lc gh issue list" 0 sh -c 'jq -n "{tool_name:\"exec_command\",tool_input:{cmd:[\"bash\",\"-lc\",\"gh issue list\"]}}" | "$1"' _ "$BG"
  expect "bash-guard allows .cmd: gh issue list" 0 sh -c 'jq -n "{tool_name:\"exec_command\",tool_input:{cmd:\"gh issue list\"}}" | "$1"' _ "$BG"
  # Codex hooks: each command exactly as .codex/hooks.json writes it, run from a subfolder of the home.
  cp -R "$SRC/.codex" "$H/"; mkdir -p "$H/wiki/sub"
  HJ="$H/.codex/hooks.json"
  [ "$(jq -r '.hooks.PreToolUse | map(.matcher) | join(",")' "$HJ")" = '.*' ] && ok || bad "Codex PreToolUse matcher must be .* (every tool reaches the dispatcher)"
  PRE=$(jq -r '.hooks.PreToolUse[0].hooks[0].command' "$HJ")
  hook() { # hook <payload file>: the PreToolUse command run as Codex runs it
    ( cd "$H/wiki/sub" && sh -c "$PRE" < "$1" ); }
  jq -n '{tool_name:"Bash",tool_input:{command:"gh auth switch -u a"}}' > "$T/p1.json"
  jq -n '{tool_name:"exec_command",tool_input:{cmd:"gh auth switch -u a"}}' > "$T/p2.json"
  jq -n '{tool_name:"Bash",tool_input:{command:"gh issue list"}}' > "$T/p3.json"
  jq -n '{tool_name:"mcp__notes__run",tool_input:{command:"gh auth switch -u a"}}' > "$T/p4.json"
  ap "$H" "$(printf '*** Begin Patch\n*** Add File: %s/wiki/howto.md\n+Never run pkill -f node here.\n*** End Patch' "$H")" > "$T/p5.json"
  ap "$H" "$P_ADD" > "$T/p6.json"
  jq -n '{tool_name:"shell",tool_input:{command:["bash","-lc","pkill -f node"]}}' > "$T/p9.json"
  jq -n '{tool_name:"local_shell",tool_input:{command:["gh","auth","switch","-u","a"]}}' > "$T/p10.json"
  expect "Codex hook blocks Bash: gh auth switch" 2 hook "$T/p1.json"
  expect "Codex hook blocks exec_command: gh auth switch" 2 hook "$T/p2.json"
  expect "Codex hook blocks shell: pkill" 2 hook "$T/p9.json"
  expect "Codex hook blocks local_shell: gh auth switch" 2 hook "$T/p10.json"
  expect "Codex hook allows a clean command" 0 hook "$T/p3.json"
  expect "Codex hook passes another tool untouched" 0 hook "$T/p4.json"
  expect "Codex hook never sends a patch to bash-guard" 0 hook "$T/p5.json"
  expect "Codex hook blocks apply_patch with a card" 2 hook "$T/p6.json"
  jq -n --arg c "$(printf "apply_patch <<'EOF'\n*** Begin Patch\n*** Add File: wiki/h.md\n+card %s\n*** End Patch\nEOF" "$CARD")" --arg d "$H" '{tool_name:"Bash",cwd:$d,tool_input:{command:$c}}' > "$T/p7.json"
  jq -n --arg c "$(printf "apply_patch <<'EOF'\n*** Begin Patch\n*** Add File: wiki/h.md\n+plain notes\n*** End Patch\nEOF")" --arg d "$H" '{tool_name:"exec_command",cwd:$d,tool_input:{cmd:$c}}' > "$T/p8.json"
  expect "Codex hook blocks a shell heredoc apply_patch with a card" 2 hook "$T/p7.json"
  expect "Codex hook allows a clean shell heredoc apply_patch" 0 hook "$T/p8.json"
  # Without jq every guard refuses (exit 2) instead of letting the call through; input jq cannot read is refused too.
  NJ="$T/nojq"; mkdir -p "$NJ"
  for t in bash sh env dirname cat awk grep sed perl git tr head ps; do x=$(command -v "$t") && ln -sf "$x" "$NJ/$t"; done
  [ ! -e "$NJ/jq" ] && ! PATH="$NJ" "$NJ/sh" -c "command -v jq" >/dev/null 2>&1 && ok || bad "the no-jq PATH must hide jq"
  expect "bash-guard without jq blocks a clean command" 2 sh -c 'PATH="$1" "$2" < "$3"' _ "$NJ" "$BG" "$T/p3.json"
  PATH="$NJ" "$BG" < "$T/p3.json" 2>&1 | grep -q 'jq is not installed' && ok || bad "bash-guard without jq must name jq"
  expect "sensitive-guard without jq blocks" 2 sh -c 'PATH="$1" "$2" < "$3"' _ "$NJ" "$SG" "$T/p6.json"
  expect "Codex hook without jq blocks another tool" 2 sh -c 'PATH="$1" "$2" < "$3"' _ "$NJ" "$H/scripts/hooks/codex-pre-tool" "$T/p4.json"
  printf 'not json' > "$T/bad.json"
  expect "bash-guard blocks input that is not JSON" 2 sh -c '"$1" < "$2"' _ "$BG" "$T/bad.json"
  expect "sensitive-guard blocks input that is not JSON" 2 sh -c '"$1" < "$2"' _ "$SG" "$T/bad.json"
  expect "Codex hook blocks input that is not JSON" 2 sh -c '"$1" < "$2"' _ "$H/scripts/hooks/codex-pre-tool" "$T/bad.json"
  expect "bash-guard still allows a payload with no command" 0 sh -c 'echo "{}" | "$1"' _ "$BG"
  for ev in SessionStart SessionEnd; do
    c=$(jq -r --arg e "$ev" '.hooks[$e][0].hooks[0].command' "$HJ")
    f=$(cd "$H/wiki/sub" && sh -c "printf '%s\n' $c" | head -1)
    [ -x "$f" ] && ok || bad "Codex $ev hook command must name an executable script ($f)"
  done
fi

# ---------------------------------------------------------------- checks
if sel checks; then
  H="$T/ck"; mkhome "$H"
  cp "$SRC/CLAUDE.md" "$H/CLAUDE.md"; ( cd "$H" && ln -s CLAUDE.md AGENTS.md && mkdir -p .claude/skills .agents && ln -s ../.claude/skills .agents/skills )
  ( cd "$H" && git add -A && git -c user.name=t -c user.email=test@users.noreply.github.com commit -qm init --no-verify )
  expect "checks pass on a clean home" 0 "$H/scripts/checks/run"
  ( cd "$H" && sed -i.bak '/BUFFER 2\/4/d' CLAUDE.md && rm CLAUDE.md.bak )
  expect "checks fail when a buffer line is gone" 1 "$H/scripts/checks/run"
  ( cd "$H" && git checkout -q CLAUDE.md )
  ( cd "$H" && head -c 17000 /dev/zero | tr '\0' 'x' >> CLAUDE.md )
  expect "checks fail when CLAUDE.md is above 16 KiB" 1 "$H/scripts/checks/run"
  ( cd "$H" && git checkout -q CLAUDE.md && rm AGENTS.md && ln -s "$H/CLAUDE.md" AGENTS.md )
  expect "checks fail on an absolute symlink" 1 "$H/scripts/checks/run"
  ( cd "$H" && rm AGENTS.md && ln -s CLAUDE.md AGENTS.md )
  printf '### D-1 a\n### D-1 b\n' > "$H/DECISIONS.md"; ( cd "$H" && git add DECISIONS.md )
  expect "checks fail on duplicate decision ids" 1 "$H/scripts/checks/run"
  printf '### D23 \xe2\x80\x94 a\n### D23 \xe2\x80\x94 b\n' > "$H/DECISIONS.md"; ( cd "$H" && git add DECISIONS.md )
  expect "checks fail on a duplicate id in the dash format" 1 "$H/scripts/checks/run"
  printf '### D23 \xe2\x80\x94 a\n### D24 \xe2\x80\x94 b\n' > "$H/DECISIONS.md"; ( cd "$H" && git add DECISIONS.md )
  expect "checks pass on distinct ids in the dash format" 0 "$H/scripts/checks/run"
  mkdir -p "$H/openspec"; echo x > "$H/openspec/a.md"; ( cd "$H" && git add openspec )
  expect "checks fail on a base-only path in a home" 1 "$H/scripts/checks/run"
  ( cd "$H" && git rm -rq --cached openspec && rm -rf openspec )
  printf 'note\n' > "$H/note.md"; ( cd "$H" && git add note.md ); printf 'note: call %s\n' "$PHONE" > "$H/note.md"
  expect "pre-commit (staged) checks the index: a phone only in the working tree passes" 0 "$H/scripts/checks/run" --staged
  ( cd "$H" && git add note.md ); printf 'note\n' > "$H/note.md"
  expect "pre-commit (staged) fails on a phone number only in the index" 1 "$H/scripts/checks/run" --staged
  ( cd "$H" && git rm -qf --cached note.md && rm note.md )
  expect "checks pass again after the fixes" 0 "$H/scripts/checks/run"
fi

# ---------------------------------------------------------------- recommendations
if sel recommendations; then
  ids=$(sed -n 's/^- `\([a-z0-9-]*\)`: .*/\1/p' "$SRC/recommendations.md")
  [ "$(printf '%s\n' "$ids" | grep -c .)" = 12 ] && ok || bad "recommendations: recommendations.md lists 12 ids"
  ( cd "$SRC" && grep -rhoE '\[rec: [a-z0-9-]+\]' CLAUDE.md .claude/skills ) | sed 's/^\[rec: //; s/\]$//' | sort -u > "$T/used"
  missing=$(printf '%s\n' "$ids" | sort -u | comm -13 - "$T/used")
  [ -z "$missing" ] && ok || bad "recommendations: marked ids not in recommendations.md: $missing"
  unused=$(printf '%s\n' "$ids" | sort -u | comm -23 - "$T/used")
  [ -z "$unused" ] && ok || bad "recommendations: listed ids marked nowhere: $unused"
  H="$T/rec"; mkhome "$H"; cp "$SRC/recommendations.md" "$H/"
  HOME_ROOT=$H bash -c '. "$0"; rec_on short-final' "$SRC/scripts/lib/config" && ok || bad "recommendations: unset means on"
  printf 'rec.default=off\nrec.tab-names=on\n' >> "$H/home.config"; mkdir -p "$H/.local"; printf 'rec.caffeinate=on\n' > "$H/.local/config"
  HOME_ROOT=$H bash -c '. "$0"; ! rec_on short-final && rec_on tab-names && rec_on caffeinate' "$SRC/scripts/lib/config" && ok || bad "recommendations: rec.default=off with own lines"
fi

# ---------------------------------------------------------------- facts stub (Dreams sink)
# No script here uses this stub; eval harnesses outside this repo run it, so this group is its only proof.
if sel facts; then
  export FACTS_STUB_LOG="$T/facts.log" FACTS_STUB_STORE="$T/facts.json"
  out=$(printf '%s\n' '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{}}' \
    '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"fact_propose","arguments":{"category":"Preference","key":"Favourite Colour","value":"teal","source":"test"}}}' \
    | "$SRC/scripts/tests/stubs/facts-mcp")
  pid=$(printf '%s\n' "$out" | sed -n 2p | jq -r '.result.content[0].text | fromjson | .proposal_id')
  [ -n "$pid" ] && [ "$pid" != null ] && ok || bad "facts stub: no proposal id"
  [ ! -f "$FACTS_STUB_STORE" ] && ok || bad "facts stub: propose must not save"
  call() { printf '{"jsonrpc":"2.0","id":3,"method":"tools/call","params":{"name":"fact_save","arguments":{"proposal_id":"%s","confirmed":%s}}}\n' "$pid" "$1" | "$SRC/scripts/tests/stubs/facts-mcp" | jq -r '.result.content[0].text | fromjson | .saved'; }
  [ "$(call false)" = false ] && [ ! -f "$FACTS_STUB_STORE" ] && ok || bad "facts stub: unconfirmed save must not store"
  [ "$(call true)" = true ] && [ "$(jq length "$FACTS_STUB_STORE")" = 1 ] && ok || bad "facts stub: confirmed save must store once"
fi

# ---------------------------------------------------------------- other test files
for f in "$SRC"/scripts/tests/*.test.sh; do
  [ -f "$f" ] || continue
  g=$(basename "$f" .test.sh); sel "$g" || continue
  if bash "$f" > "$T/sub.out" 2>&1; then ok; else bad "$g tests"; sed -n '1,20p' "$T/sub.out" | sed 's/^/    /'; fi
done

echo "tests: $PASS passed, $FAILN failed"
[ "$FAILN" = 0 ]
