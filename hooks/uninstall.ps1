# minions — standalone hook uninstaller for Claude Code (Windows PowerShell)
$ErrorActionPreference = "Stop"

$ClaudeDir = Join-Path $env:USERPROFILE ".claude"
$HooksDir = Join-Path $ClaudeDir "hooks"
$Settings = Join-Path $ClaudeDir "settings.json"

$HookFiles = @("minions-classify.js", "minions-activate.js", "minions-mode-tracker.js", "minions-pretooluse.js", "minions-statusline.sh", "minions-statusline.ps1")

foreach ($hook in $HookFiles) {
    $p = Join-Path $HooksDir $hook
    if (Test-Path $p) {
        Remove-Item $p -Force
        Write-Host "  Removed: $p"
    }
}

if (Test-Path $Settings) {
    Copy-Item $Settings "$Settings.bak" -Force
    $env:MINIONS_SETTINGS = $Settings -replace '\\', '/'
    $nodeScript = @'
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
  // minions-statusline also rendered caveman's badge (if active) by reading
  // its flag file directly. Try to hand the slot back to caveman's own
  // script rather than just deleting statusLine outright.
  const glob = require('fs').readdirSync;
  let restored = false;
  try {
    const cacheDir = process.env.USERPROFILE + '\\.claude\\plugins\\cache\\caveman\\caveman';
    if (fs.existsSync(cacheDir)) {
      const versions = fs.readdirSync(cacheDir);
      for (const v of versions) {
        const candidate = cacheDir + '\\' + v + '\\hooks\\caveman-statusline.ps1';
        if (fs.existsSync(candidate)) {
          settings.statusLine = { type: 'command', command: 'powershell -ExecutionPolicy Bypass -File "' + candidate + '"' };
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
'@
    node -e $nodeScript
}

Write-Host ""
Write-Host "Uninstalled. Level/log/exception files (~/.claude/.minions-*) were left in place." -ForegroundColor Green
Write-Host "Delete them manually if you want a clean slate."
