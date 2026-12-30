# PowerShell 7 Profile — Last Bus Home UI
$hyprUiPath = Join-Path $PSScriptRoot 'hypr-ui.ps1'
if (Test-Path -LiteralPath $hyprUiPath) {
    . $hyprUiPath
}

$starshipCache = Join-Path $HOME '.config\.starship-init.ps1'
$starshipExe = $null
foreach ($candidate in @(
    'C:\Program Files\starship\bin\starship.exe',
    (Join-Path $env:LOCALAPPDATA 'Microsoft\WinGet\Links\starship.exe'),
    (Join-Path $env:LOCALAPPDATA 'Programs\starship\starship.exe')
)) {
    if ($candidate -and (Test-Path -LiteralPath $candidate)) {
        $starshipExe = $candidate
        break
    }
}
if (-not $starshipExe) {
    $cmdInfo = Get-Command starship -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($cmdInfo) { $starshipExe = $cmdInfo.Source }
}

$needInit = -not (Test-Path -LiteralPath $starshipCache)
if (-not $needInit -and $starshipExe) {
    $needInit = [System.IO.File]::GetLastWriteTimeUtc($starshipExe) -gt [System.IO.File]::GetLastWriteTimeUtc($starshipCache)
}

if ($needInit -and $starshipExe) {
    $cacheDir = Split-Path -Parent $starshipCache
    if (-not (Test-Path -LiteralPath $cacheDir)) {
        New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null
    }
    & $starshipExe init powershell --print-full-init | Set-Content -Path $starshipCache -Encoding utf8
}

if (Test-Path -LiteralPath $starshipCache) {
    . $starshipCache
}
