![minions banner](assets/banner.png)

# minions

Claude Code asks before every risky action. Sometimes that's exactly what you
want. Sometimes you're deep in a throwaway branch and just want it to go.
**minions** gives you four levels of "how much do I trust you right now,"
and — critically — it never quietly disables the guardrails. When you tell
it to trust you completely, it keeps a receipt.

> **Disclaimer:** This project is not affiliated with, endorsed by, or
> sponsored by Illumination, Universal Pictures, or any owner of the
> *Minions* / *Despicable Me* franchise. "minions" and the level nicknames
> (Stuart, Kevin, Bob, Gru) are used descriptively and are not official
> trademarks or artwork of that franchise.

![Four levels compared: Stuart asks every time, Kevin auto-approves reads/edits, Bob auto-approves everything but a blocklist, Gru auto-approves everything and logs it](screenshots/levels-comparison.svg)

*Mockup built from this plugin's actual hook output (see `hooks/minions-pretooluse.js`) — not a live screen capture, but the exact `permissionDecisionReason` strings the hook produces.*

## The four levels

| Level | Nickname | What auto-approves | What still asks |
|---|---|---|---|
| `stuart` | cautious | nothing | everything (default Claude Code behavior) |
| `kevin` | assistant | reads and local edits (Read/Edit/Write/Glob/Grep) | anything networked, shared, or destructive |
| `bob` | foreman | almost everything | a hardcoded blocklist: force-push, `rm -rf`, `DROP`/`TRUNCATE`, publish/release commands, secret files (`.env`, `id_rsa`, `*.pem`) |
| `gru` | full send | literally everything, including the blocklist | nothing — but every blocklist-worthy action gets logged |

Switch with `/minions <level>`, e.g. `/minions bob`. Bare `/minions` defaults
to `kevin`. Say "stop minions" or `/minions stuart` to go back to normal.

## Statusline badge

Whichever minion is active shows up in your terminal's statusline, in that
minion's own color, for as long as the level stays above `stuart`:

![Statusline badge examples: no badge at stuart, blue KEVIN, gold BOB, red GRU shown next to an orange CAVEMAN badge](screenshots/statusline-badges.svg)

- `stuart` → no badge (default Claude Code statusline, untouched)
- `kevin` → blue `[KEVIN]`
- `bob` → gold `[BOB]`
- `gru` → red `[GRU]`

If you also run the [caveman](https://github.com/JuliusBrussee/caveman)
plugin, `hooks/minions-statusline.sh`/`.ps1` reads its flag file directly and
renders `[CAVEMAN]` alongside the minions badge — installing minions won't
silently drop caveman's badge from a shared statusline slot.

**Plugin installs:** `/plugin install minions` wires the SessionStart/
UserPromptSubmit/PreToolUse hooks automatically, but Claude Code's plugin
system doesn't have a manifest field for statusline — that's a single
top-level `statusLine` key in `~/.claude/settings.json`, and only one thing
can own it. Point it at the installed hook once, e.g. on Windows:

```
"statusLine": {
  "type": "command",
  "command": "powershell -ExecutionPolicy Bypass -File \"<path from `claude plugin list` cache dir>\\hooks\\minions-statusline.ps1\""
}
```

or on macOS/Linux:

```
"statusLine": {
  "type": "command",
  "command": "bash \"<path from `claude plugin list` cache dir>/hooks/minions-statusline.sh\""
}
```

**Standalone installs** (`hooks/install.ps1` / `hooks/install.sh`) do this
step for you automatically, merging with an existing caveman statusline if
one is found.

## The Gru safety net

Gru doesn't ask you before anything — that's the point. But every action that
would have tripped Bob's blocklist (force-push, destructive deletes, publish
commands, secret file writes, etc.) gets appended to
`~/.claude/.minions-log.jsonl` as it happens.

Run `/minions-review` whenever you want to see what Gru did without you.
Claude reads the log, groups it by action type with real examples, and asks
you — via a normal multi-select prompt — which of those action types you want
to permanently demote back to "always ask." That becomes a **little gru**: a
standing exception in `~/.claude/.minions-exceptions.json` that overrides
*any* level, including a future Gru session. Exceptions persist until you
remove them from that file.

This means Gru gets safer the more you use it, instead of staying a static
blanket bypass.

## Install

**As a plugin (recommended):**

```
/plugin marketplace add /path/to/minions-plugin
/plugin install minions
```

(On this machine, that's `/plugin marketplace add C:\Users\trckn\minions-plugin`.)

**Standalone (no plugin system):** run `hooks/install.ps1` (Windows) or
`hooks/install.sh` (macOS/Linux). This copies the hook scripts into
`~/.claude/hooks/` and registers them plus the statusline in
`~/.claude/settings.json`. Run `hooks/uninstall.ps1` / `hooks/uninstall.sh` to
remove them again. Note: standalone install gets the three hooks (level
switching, auto-approval, status badge) but not the `/minions` /
`/minions-review` slash commands — those are plugin-only. Switch levels by
typing `/minions bob` anyway (the hook still parses it), you just won't get
the command's summary reply or `/minions-review`'s guided walkthrough — do
that part manually by asking Claude to read `~/.claude/.minions-log.jsonl`.

## Files it touches

- `~/.claude/.minions-level` — current level (plain text)
- `~/.claude/.minions-log.jsonl` — append-only log of extreme/blocklist actions taken
- `~/.claude/.minions-exceptions.json` — your "little gru" list of permanent exceptions

None of these are committed anywhere or leave your machine.

## What "risk category" means

The classifier (`hooks/minions-classify.js`) buckets every tool call into:

- **read** — Read/Glob/Grep/TodoWrite
- **local-write** — Edit/Write/NotebookEdit, and Bash commands that don't
  match anything on the extreme list
- **network** — WebFetch/WebSearch, `git push`, `curl`, `gh ...`
- **extreme** — force-push, `rm -rf`/`Remove-Item -Recurse -Force`,
  `git reset --hard`, `DROP`/`TRUNCATE`/unquantified `DELETE FROM`,
  publish/release commands, wide-open chmod, shutdown/kill commands,
  container/cluster prune-and-delete, and writes to secret-looking files

It's heuristic pattern matching, not a sandboxed guarantee — a sufficiently
weird command can dodge the extreme-list regexes. Bob's blocklist and Gru's
log are a safety net for the common cases, not a substitute for judgment
about what you're pointing Claude at.

## Caveats

- This changes what Claude Code will do *without asking you*. Only run
  `bob`/`gru` in repos and directories you're comfortable with Claude having
  a long leash in.
- The PreToolUse hook fails silent (falls through to normal prompting) on any
  internal error — a broken hook should never be a way to accidentally
  auto-approve something.
- Exceptions match on the classifier's internal pattern id or exact tool
  name, not free-text — they're only ever created through `/minions-review`,
  never hand-edited (though the JSON is plain and you're welcome to).
