# claude-code-config

Backup of my personal [Claude Code](https://docs.anthropic.com/en/docs/claude-code) configuration.

## Contents

| File | Purpose |
|------|---------|
| `settings.json` | Global Claude Code settings (permissions, plugins, statusLine command, feature toggles) |
| `statusline.sh` | Custom status line script |

## Status line

Three-line status line rendered from the Claude Code stdin payload plus the 5-hour session block reported by [`ccusage`](https://github.com/ryoppippi/ccusage):

```
📁 ~/path/to/project  🌿 branch
🤖 Opus 4.6  🧠 ████░░░░░░ 42% (57% left)
⏱  5h ██████░░░░ 61% · 🔄 resets in 1h 54m
```

- **Line 1** — working directory (with `~` shorthand) and current git branch.
- **Line 2** — model name and a 10-block context-window bar (green/yellow/red by usage).
- **Line 3** — the active 5-hour Claude subscription window: elapsed-% bar and time until reset.

### Requirements

- `jq` for JSON parsing
- `bun` (for `bunx`) to run `ccusage` on demand
- macOS `date` (uses `-j -u -f` flags). On Linux, swap the `date` parsing for GNU `date -d`.

The 5-hour block data is cached at `/tmp/claude-statusline-ccusage.json` for 30 seconds and refreshed in the background so the statusline never blocks on `bunx`.

## Install

```bash
cp settings.json  ~/.claude/settings.json
cp statusline.sh  ~/.claude/statusline.sh
chmod +x ~/.claude/statusline.sh
```

The `statusLine` entry in `settings.json` already points at `~/.claude/statusline.sh`.
