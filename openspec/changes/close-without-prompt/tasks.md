## 1. Terminal helpers
- [x] 1.1 tmux panes as tabs in the real backend; `open --tmux` (HOME-496)
- [x] 1.2 `close` and `park` refuse the calling session (HOME-497)
- [x] 1.3 Stop the session's own helpers after it exits; `term.helpers_re` (HOME-498)
- [x] 1.4 Fake backend and `term.test.sh`: each rule has a case that passes and one that is refused

## 2. Prompt-free close
- [x] 2.1 `templates/settings.json`: allow `close` and `park`, keep `--adopt` asked (HOME-499); checked with a real Claude Code run in default permission mode
- [x] 2.2 Briefs: the orchestrate skill says to write them with the file tool; `bash-guard` stays as it is

## 3. Docs and release
- [x] 3.1 Orchestrate skill, term.sh header, CHANGELOG, VERSION
- [ ] 3.2 Live check on a real tmux pane: close one finished session with no prompt; a refused case stays refused
