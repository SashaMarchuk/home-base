## ADDED Requirements

### Requirement: HOME-500 Heredoc text is no command
The bash guard SHALL skip the body of a heredoc fed to a text-only command (`cat`, `tee`, `gh`, `git`, `home-log`, `pbcopy`, `wc`, `jq`, `grep`, `head`, `tail`, `sort`) when its delimiter is quoted (`<<'EOF'`, `<<"EOF"`, `<<\EOF`), read only the body lines that hold `$(` or a backquote when the delimiter is bare, and read every line as before when the heredoc is fed to any other command or its line pipes the text on (`|`, `<(`, `>(`).

#### Scenario: A brief that mentions a kill
- **WHEN** a session runs `cat > brief.md <<'EOF'` with a body line `kill 12345 only after the check`
- **THEN** the command is allowed

#### Scenario: A heredoc that runs
- **WHEN** a session runs `bash <<'EOF'`, `cat <<'EOF' | bash` or `cat <<EOF` with a body line `$(kill -9 -1)`
- **THEN** the command is blocked

#### Scenario: A command after the heredoc
- **WHEN** the line after the closing delimiter is `kill -9 -1`
- **THEN** the command is blocked
