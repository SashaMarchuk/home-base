## ADDED Requirements

### Requirement: HOME-500 Heredoc text is no command
The bash guard SHALL skip the body of a heredoc fed to a text-only command (`cat`, `tee`, `home-log`, `pbcopy`, `wc`, `jq`, `grep`, `head`, `tail`, `sort`, `git commit` or `tag`, `gh issue`, `pr`, `api`, `release`, `gist` or `label`; a `git` or `gh` alias never counts, as it may run a shell; a command given by another path than `scripts/home-log`, `/bin/` or `/usr/bin/`, a bare `home-log`, or one with an assignment such as `PATH=` before it never counts) when its delimiter is quoted (`<<'EOF'`, `<<"EOF"`, `<<\EOF`) and parsed exactly, and SHALL read every line as before when the delimiter is bare (the body expands), cannot be read as one plain word, the heredoc is fed to any other command, sits in a `$(…)` or backquotes whose command is not text-only, its line holds more than one command (`|`, `;`, `&`, `<(`, `>(`, a redirection to a descriptor other than 1 or 2) or goes on with a backslash, or any line before or after it is not a skipped heredoc or a bare closing `)`, `"` or backquote line (the text may be run later in the same command).

#### Scenario: A brief that mentions a kill
- **WHEN** a session runs `cat > brief.md <<'EOF'` with a body line `kill 12345 only after the check`
- **THEN** the command is allowed

#### Scenario: A heredoc that runs
- **WHEN** a session runs `bash <<'EOF'`, `cat <<'EOF' | bash`, `sh -c "$(cat <<'EOF'` or `cat <<EOF` with `$(` and a kill line in the body
- **THEN** the command is blocked

#### Scenario: A command after the heredoc
- **WHEN** the line after the closing delimiter is `kill -9 -1`, or `bash x.sh` after `cat > x.sh <<'EOF'` with a kill line in the body
- **THEN** the command is blocked
