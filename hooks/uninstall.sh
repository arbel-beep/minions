#!/usr/bin/env bash
# minions — standalone hook uninstaller for Claude Code (macOS/Linux)
set -euo pipefail

CLAUDE_DIR="$HOME/.claude"
HOOKS_DIR="$CLAUDE_DIR/hooks"
SETTINGS="$CLAUDE_DIR/settings.json"

HOOK_FILES=(minions-classify.js minions-activate.js minions-mode-tracker.js minions-pretooluse.js minions-statusline.sh minions-statusline.ps1)

for f in "${HOOK_FILES[@]}"; do
  p="$HOOKS_DIR/$f"
  if [ -f "$p" ]; then
    rm -f "$p"
    echo "  Removed: $p"
  fi
done

if [ -f "$SETTINGS" ]; then
  cp "$SETTINGS" "$SETTINGS.bak"
  MINIONS_SETTINGS="$SETTINGS" node -e "
const fs = require('fs');
const settingsPath = process.env.MINIONS_SETTINGS;
const settings = JSON.parse(fs.readFileSync(settingsPath, 'utf8'));
if (settings.hooks) {
  for (const event of ['SessionStart', 'UserPromptSubmit', 'PreToolUse']) {
    if (settings.hooks[event]) {
      settings.hooks[event] = settings.hooks[event].filter(e =>
        !(e.hooks && e.hooks.some(h => h.command && h.command.includes('minions')))
      );
      if (settings.hooks[event].length === 0) delete settings.hooks[event];
    }
  }
}
if (typeof settings.statusLine === 'object' && settings.statusLine && settings.statusLine.command && settings.statusLine.command.includes('minions')) {
  let restored = false;
  try {
    const cacheDir = process.env.HOME + '/.claude/plugins/cache/caveman/caveman';
    if (fs.existsSync(cacheDir)) {
      for (const v of fs.readdirSync(cacheDir)) {
        const candidate = cacheDir + '/' + v + '/hooks/caveman-statusline.sh';
        if (fs.existsSync(candidate)) {
          settings.statusLine = { type: 'command', command: 'bash \"' + candidate + '\"' };
          restored = true;
          break;
        }
      }
    }
  } catch (_) {}
  if (!restored) delete settings.statusLine;
}
fs.writeFileSync(settingsPath, JSON.stringify(settings, null, 2) + '\n');
console.log('  Hooks unwired from settings.json');
"
fi

echo ""
echo "Uninstalled. Level/log/exception files (~/.claude/.minions-*) were left in place."
echo "Delete them manually if you want a clean slate."
