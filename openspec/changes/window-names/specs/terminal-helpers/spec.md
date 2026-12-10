## ADDED Requirements

### Requirement: HOME-535 A launch names its window
After `term.sh` opens a tab (open, resume, reopen, thaw) in the window of a place (a role's window, or a group's while `term.groups` or `--group` places it), it SHALL set that window's title to the place's name when the title differs, through the iTerm2 Python API (`term.iterm_python`), typing nothing. A tab opened in the current window or in a tmux pane SHALL leave every window title as it is; a failure SHALL be a note only and never fail the launch.

#### Scenario: A new window of a group
- **WHEN** `term.sh open <a folder of g1>` opens a new window and `term.group.g1.title=Group One`
- **THEN** the window's title is "Group One"

#### Scenario: A window renamed by hand
- **WHEN** a tab of g1 opens in the g1 window whose title is "Wrong"
- **THEN** the title is "Group One" again

### Requirement: HOME-536 A launched tab shows its session's name
After a launch, `term.sh` SHALL check that the tab shows the session's name (the one it passes with `--name`, or the name recorded at adopt) with a detached one-shot that waits up to `TERM_SH_NAME_WAIT` seconds for the agent to show it, and SHALL set the tab's title to that name only when the tab still lacks it. A tab split into panes SHALL never get a title.

#### Scenario: The agent shows its name
- **WHEN** the resumed session sets its title to its name within the wait
- **THEN** no title is set on the tab and its status mark stays

#### Scenario: A resumed tab shows "Chat"
- **WHEN** the tab still shows "Chat" at the end of the wait
- **THEN** the tab's title is set to the session's name

### Requirement: HOME-537 The name of a group without a title
A group's window name SHALL be `term.group.<g>.title` (`.local/config`), else the name kept in `.local/window-titles.json`, else the answer of the namer (`term.name_window`, default `scripts/term/name-window`, bounded by `TERM_SH_NAMER_WAIT` seconds; `off`: none), asked only for a group with folders and kept, else the group's key with a capital first letter.

#### Scenario: The namer is asked once
- **WHEN** two tabs of a group with no title open one after the other
- **THEN** the namer was asked once and both use its answer

### Requirement: HOME-538 Checking the names of live tabs
`term.sh names` SHALL name each live tab this home registered after its session and its window after its place when that window holds live tabs of that one place only, print one line per check, type nothing and write no registry entry; `--dry-run` SHALL print the plan only, and with no namer it SHALL exit 3. `regroup` SHALL run the same check after its moves.

#### Scenario: A shared window
- **WHEN** a window holds tabs of g1 and g2
- **THEN** `names` leaves that window's title as it is

### Requirement: HOME-539 An adopted tab keeps its title as its name
`term.sh adopt` SHALL record a Claude Code tab's title as the entry's name unless it is generic ("Chat", "claude", "codex", a shell's name or empty), and a reopen of that entry SHALL pass it with `--name`.

#### Scenario: An adopted tab after a reboot
- **WHEN** a tab titled "Fix the login page" is adopted and later reopened
- **THEN** its launch line ends with `--name 'Fix the login page'`
