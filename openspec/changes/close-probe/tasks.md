## 1. Build
- [x] 1.1 `box_probe` in `term.sh`, used by send, close, park and freeze (hard and soft); an empty box is probed too
- [x] 1.2 `box_raw`/`box_lines`: Codex box, Codex dialog hints, a Claude Code draft taller than its box
- [x] 1.3 `.local/box-log.jsonl`, `.local/drafts/`, `box=` in the CLOSED/PARKED lines, the registry and the park checkpoint
- [x] 1.4 `state` exits 3 on `draft`; new verb `probe`
- [x] 1.5 Fake-backend tests in both directions and parsing tests on real screens of Claude Code and Codex
- [x] 1.6 Real-tab check on throwaway tabs (iTerm and tmux, Claude Code and Codex): empty box, placeholder, one-line draft, multi-line draft, dialog, busy

Real-tab results (09.12): tmux and iTerm, Claude Code: placeholder and a dim prompt suggestion -> suggestion (the suggestion came back after the backspace and was logged); one-line and multi-line drafts -> draft, unchanged after the probe, refused by close; `state && close` stopped at state; dialog and busy -> not probed. Codex (tmux): placeholder -> suggestion, multi-line draft -> draft, `/model` picker -> dialog. Known limit: this Codex version draws no busy marker on screen while a turn streams, so a running Codex turn is not seen; the probe's x and backspace go into its composer and leave it as it was.
