# minions — standalone hook installer for Claude Code (Windows PowerShell)
# Installs: SessionStart, UserPromptSubmit, PreToolUse hooks + statusline badge.
# Usage: powershell -ExecutionPolicy Bypass -File hooks\install.ps1 [-Force]
param(
    [switch]$Force
)

$ErrorActionPreference = "Stop"

if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Write-Host "ERROR: 'node' is required to install minions hooks." -ForegroundColor Red
    exit 1
}

$ClaudeDir = Join-Path $env:USERPROFILE ".claude"
$HooksDir = Join-Path $ClaudeDir "hooks"
$Settings = Join-Path $ClaudeDir "settings.json"

$HookFiles = @("minions-classify.js", "minions-activate.js", "minions-mode-tracker.js", "minions-pretooluse.js", "minions-statusline.sh", "minions-statusline.ps1")

$ScriptDir = if ($PSScriptRoot) { $PSScriptRoot } else { $null }

if (-not $Force) {
    $AllFilesPresent = $true
    foreach ($hook in $HookFiles) {
        if (-not (Test-Path (Join-Path $HooksDir $hook))) {
            $AllFilesPresent = $false
            break
        }
    }
    $HooksWired = $false
    if ($AllFilesPresent -and (Test-Path $Settings)) {
        try {
            $settingsObj = Get-Content $Settings -Raw | ConvertFrom-Json
            $hasMinionsHook = {
                param([string]$eventName)
                if (-not $settingsObj.hooks) { return $false }
                $entries = $settingsObj.hooks.$eventName
                if (-not $entries) { return $false }
                foreach ($entry in $entries) {
                    if ($entry.hooks) {
                        foreach ($hookDef in $entry.hooks) {
                            if ($hookDef.command -and $hookDef.command.Contains("minions")) { return $true }
                        }
                    }
                }
                return $false
            }
            $HooksWired = (& $hasMinionsHook "SessionStart") -and (& $hasMinionsHook "UserPromptSubmit") -and (& $hasMinionsHook "PreToolUse")
        } catch {
            $HooksWired = $false
        }
    }
    if ($AllFilesPresent -and $HooksWired) {
        Write-Host "minions hooks already installed in $HooksDir"
        Write-Host "  Re-run with -Force to overwrite: powershell -File hooks\install.ps1 -Force"
        exit 0
    }
}

Write-Host "Installing minions hooks..."

if (-not (Test-Path $HooksDir)) {
    New-Item -ItemType Directory -Path $HooksDir -Force | Out-Null
}

foreach ($hook in $HookFiles) {
    $dest = Join-Path $HooksDir $hook
    $localSource = if ($ScriptDir) { Join-Path $ScriptDir $hook } else { $null }
    if (-not $localSource -or -not (Test-Path $localSource)) {
        Write-Host "ERROR: missing source file $hook next to this script." -ForegroundColor Red
        exit 1
    }
    Copy-Item $localSource $dest -Force
    Write-Host "  Installed: $dest"
}

if (-not (Test-Path $Settings)) {
    Set-Content -Path $Settings -Value "{}"
}
Copy-Item $Settings "$Settings.bak" -Force

$env:MINIONS_SETTINGS = $Settings -replace '\\', '/'
$env:MINIONS_HOOKS_DIR = $HooksDir -replace '\\', '/'

$nodeScript = @'
const fs = require('fs');
const settingsPath = process.env.MINIONS_SETTINGS;
const hooksDir = process.env.MINIONS_HOOKS_DIR;
const managedStatusLinePath = hooksDir + '/minions-statusline.ps1';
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
        command: 'node "' + hooksDir + '/' + scriptName + '"',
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

// Statusline: minions-statusline.ps1 already merges in the caveman plugin's
// badge (by reading its flag file directly), so it's safe to take over the
// slot if nothing else has claimed it, or if caveman already has.
if (!settings.statusLine) {
  settings.statusLine = {
    type: 'command',
    command: 'powershell -ExecutionPolicy Bypass -File "' + managedStatusLinePath + '"'
  };
  console.log('  Statusline badge configured.');
} else {
  const cmd = typeof settings.statusLine === 'string'
    ? settings.statusLine
    : (settings.statusLine.command || '');
  if (cmd.includes(managedStatusLinePath)) {
    console.log('  Statusline badge already configured.');
  } else if (cmd.includes('caveman-statusline')) {
    settings.statusLine = {
      type: 'command',
      command: 'powershell -ExecutionPolicy Bypass -File "' + managedStatusLinePath + '"'
    };
    console.log('  Statusline badge configured (now shows [CAVEMAN] + minions level; minions-statusline.ps1 renders both).');
  } else {
    console.log('  NOTE: Existing statusline detected - minions badge NOT added.');
    console.log('        See README.md to merge it into your existing statusline.');
  }
}

fs.writeFileSync(settingsPath, JSON.stringify(settings, null, 2) + '\n');
console.log('  Hooks wired in settings.json');
'@

node -e $nodeScript

Write-Host ""
Write-Host "Done! Restart Claude Code to activate." -ForegroundColor Green
Write-Host "Switch levels with /minions stuart|kevin|bob|gru. Review Gru's log with /minions-review."
