# minions — statusline badge. Shows the active minion's name in its own
# color for as long as a level above "stuart" is active. Also preserves the
# caveman plugin's badge (if that's active too) by reading its flag file
# directly, so installing minions doesn't silently drop caveman's badge from
# a shared statusLine slot.

$Esc = [char]27
$Out = ""

$CavemanFlag = Join-Path $HOME ".claude/.caveman-active"
if (Test-Path $CavemanFlag) {
    $Mode = ""
    try { $Mode = (Get-Content $CavemanFlag -ErrorAction Stop | Select-Object -First 1).Trim() } catch {}
    if ([string]::IsNullOrEmpty($Mode) -or $Mode -eq "full") {
        $Out += "${Esc}[38;5;172m[CAVEMAN]${Esc}[0m"
    } else {
        $Out += "${Esc}[38;5;172m[CAVEMAN:$($Mode.ToUpperInvariant())]${Esc}[0m"
    }
}

$LevelFile = Join-Path $HOME ".claude/.minions-level"
$Level = "stuart"
if (Test-Path $LevelFile) {
    $Level = (Get-Content $LevelFile -Raw).Trim()
}

$Color = ""
$Name = ""
switch ($Level) {
    "kevin" { $Color = "${Esc}[1;38;5;33m";  $Name = "KEVIN" }
    "bob"   { $Color = "${Esc}[1;38;5;178m"; $Name = "BOB" }
    "gru"   { $Color = "${Esc}[1;38;5;196m"; $Name = "GRU" }
}

if ($Name -ne "") {
    if ($Out -ne "") { $Out += " " }
    $Out += "${Color}[$Name]${Esc}[0m"
}

[Console]::Write($Out)
