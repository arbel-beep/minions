#!/usr/bin/env bash
# minions — standalone hook installer for Claude Code (macOS/Linux)
# Usage: bash hooks/install.sh [--force]
set -euo pipefail

FORCE=false
[ "${1:-}" = "--force" ] && FORCE=true

if ! command -v node >/dev/null 2>&1; then
  echo "ERROR: 'node' is required to install minions hooks." >&2
  exit 1
fi

CLAUDE_DIR="$HOME/.claude"
HOOKS_DIR="$CLAUDE_DIR/hooks"
SETTINGS="$CLAUDE_DIR/settings.json"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

HOOK_FILES=(minions-classify.js minions-activate.js minions-mode-tracker.js minions-pretooluse.js minions-statusline.sh minions-statusline.ps1)

if [ "$FORCE" = false ] && [ -f "$SETTINGS" ]; then
  all_present=true
  for f in "${HOOK_FILES[@]}"; do
    [ -f "$HOOKS_DIR/$f" ] || all_present=false
  done
  wired=$(node -e "
    try {
      const s = JSON.parse(require('fs').readFileSync('$SETTINGS','utf8'));
      const has = (e) => s.hooks && s.hooks[e] && s.hooks[e].some(x => x.hooks && x.hooks.some(h => h.command && h.command.includes('minions')));
      console.log(has('SessionStart') && has('UserPromptSubmit') && has('PreToolUse') ? 'yes' : 'no');
    } catch (e) { console.log('no'); }
  ")
  if [ "$all_present" = true ] && [ "$wired" = "yes" ]; then
    echo "minions hooks already installed in $HOOKS_DIR"
    echo "  Re-run with --force to overwrite: bash hooks/install.sh --force"
    exit 0
  fi
fi

echo "Installing minions hooks..."
mkdir -p "$HOOKS_DIR"

for f in "${HOOK_FILES[@]}"; do
  cp "$SCRIPT_DIR/$f" "$HOOKS_DIR/$f"
  echo "  Installed: $HOOKS_DIR/$f"
done
chmod +x "$HOOKS_DIR/minions-statusline.sh" 2>/dev/null || true

[ -f "$SETTINGS" ] || echo "{}" > "$SETTINGS"
cp "$SETTINGS" "$SETTINGS.bak"

MINIONS_SETTINGS="$SETTINGS" MINIONS_HOOKS_DIR="$HOOKS_DIR" node -e "
const fs = require('fs');
const settingsPath = process.env.MINIONS_SETTINGS;
const hooksDir = process.env.MINIONS_HOOKS_DIR;
const settings = JSON.parse(fs.readFileSync(settingsPath, 'utf8'));
if (!settings.hooks) settings.hooks = {};

function ensureHook(eventName, scriptName, statusMessage, matcher) {
  if (!settings.hooks[eventName]) settings.hooks[eventName] = [];
  const has = settings.hooks[eventName].some(e =>
    e.hooks && e.hooks.some(h => h.command && h.command.includes('minions'))
  );
  if (!has) {
    const entry = {
      hooks: [{
        type: 'command',
        command: 'node \"' + hooksDir + '/' + scriptName + '\"',
        timeout: 5,
        statusMessage: statusMessage
      }]
    };
    if (matcher) entry.matcher = matcher;
    settings.hooks[eventName].push(entry);
  }
}

ensureHook('SessionStart', 'minions-activate.js', 'Loading minions...', null);
ensureHook('UserPromptSubmit', 'minions-mode-tracker.js', 'Tracking minions level...', null);
ensureHook('PreToolUse', 'minions-pretooluse.js', 'Minions checking action...', '*');

const managedStatusLinePath = hooksDir + '/minions-statusline.sh';
if (!settings.statusLine) {
  settings.statusLine = { type: 'command', command: 'bash \"' + managedStatusLinePath + '\"' };
  console.log('  Statusline badge configured.');
} else {
  const cmd = typeof settings.statusLine === 'string' ? settings.statusLine : (settings.statusLine.command || '');
  if (cmd.includes(managedStatusLinePath)) {
    console.log('  Statusline badge already configured.');
  } else if (cmd.includes('caveman-statusline')) {
    settings.statusLine = { type: 'command', command: 'bash \"' + managedStatusLinePath + '\"' };
    console.log('  Statusline badge configured (now shows [CAVEMAN] + minions level; minions-statusline.sh renders both).');
  } else {
    console.log('  NOTE: Existing statusline detected - minions badge NOT added.');
    console.log('        See README.md to merge it into your existing statusline.');
  }
}

fs.writeFileSync(settingsPath, JSON.stringify(settings, null, 2) + '\n');
console.log('  Hooks wired in settings.json');
"

echo ""
echo "Done! Restart Claude Code to activate."
echo "Switch levels with /minions stuart|kevin|bob|gru. Review Gru's log with /minions-review."
