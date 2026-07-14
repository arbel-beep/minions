$LevelFile = Join-Path $HOME ".claude\.minions-level"
$Level = "stuart"
if (Test-Path $LevelFile) {
    $Level = (Get-Content $LevelFile -Raw).Trim()
}

if ([string]::IsNullOrEmpty($Level) -or $Level -eq "stuart") {
    exit 0
}

$Upper = $Level.ToUpper()
Write-Host -NoNewline "`e[33m[MINIONS:$Upper]`e[0m"
