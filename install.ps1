# Installs the "Last Bus Home" Windows 11 terminal setup (Windows Terminal + PowerShell 7 + Starship + Maple Mono NF + CAVA/Yazi/Lazygit).
#
#   irm https://raw.githubusercontent.com/braces157/last-bus-home/main/install.ps1 | iex
#
# From a local clone: .\install.ps1 [-CoreOnly] [-SkipApps] [-SkipFont] [-WithDesktop]
# Existing files are backed up with a .bak.<timestamp> suffix before anything is overwritten.

[CmdletBinding()]
param(
    [switch]$CoreOnly,
    [switch]$SkipApps,
    [switch]$SkipFont,
    [switch]$WithDesktop,
    [string]$TestHome
)

& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'

    if ($env:LBH_CORE_ONLY -eq '1') { $CoreOnly = $true }
    if ($env:LBH_SKIP_APPS -eq '1') { $SkipApps = $true }
    if ($env:LBH_SKIP_FONT -eq '1') { $SkipFont = $true }
    if ($env:LBH_WITH_DESKTOP -eq '1') { $WithDesktop = $true }

    $repoUrl = 'https://github.com/braces157/last-bus-home'
    $mapleFontUrl = 'https://github.com/subframe7536/maple-font/releases/latest/download/MapleMono-NF.zip'
    $starshipZipUrl = 'https://github.com/starship/starship/releases/latest/download/starship-x86_64-pc-windows-msvc.zip'
    $timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'

    $isSandbox = -not [string]::IsNullOrWhiteSpace($TestHome)
    if ($isSandbox) {
        $homeDir = $TestHome
        $docsDir = Join-Path $TestHome 'Documents'
        $appDataDir = Join-Path $TestHome 'AppData\Roaming'
        $localAppDataDir = Join-Path $TestHome 'AppData\Local'
        $SkipApps = $true
        $SkipFont = $true
    } else {
        $homeDir = $HOME
        $docsDir = [Environment]::GetFolderPath('MyDocuments')
        if ([string]::IsNullOrWhiteSpace($docsDir)) { $docsDir = Join-Path $HOME 'Documents' }
        $appDataDir = $env:APPDATA
        $localAppDataDir = $env:LOCALAPPDATA
    }

    function Write-Step([string]$Msg) {
        Write-Host "==> $Msg" -ForegroundColor Cyan
    }

    function Backup-AndCopy([string]$Src, [string]$Dst) {
        $parent = Split-Path -Parent $Dst
        if (-not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
        if (Test-Path -LiteralPath $Dst) {
            Copy-Item -LiteralPath $Dst -Destination "$Dst.bak.$timestamp" -Force
        }
        Copy-Item -LiteralPath $Src -Destination $Dst -Force
    }

    function Set-JsonProp([object]$Obj, [string]$Name, [object]$Value) {
        $Obj | Add-Member -MemberType NoteProperty -Name $Name -Value $Value -Force
    }

    function Upsert-ArrayByKey([object[]]$Items, [string]$KeyName, [object]$NewItem) {
        $result = New-Object System.Collections.ArrayList
        $replaced = $false
        $targetKey = $NewItem.$KeyName
        foreach ($item in @($Items)) {
            if ($null -eq $item) { continue }
            $existingKey = $null
            if ($item.PSObject.Properties.Match($KeyName).Count -gt 0) {
                $existingKey = $item.$KeyName
            }
            if ($null -ne $existingKey -and $existingKey -eq $targetKey) {
                [void]$result.Add($NewItem)
                $replaced = $true
            } else {
                [void]$result.Add($item)
            }
        }
        if (-not $replaced) {
            [void]$result.Add($NewItem)
        }
        return ,$result.ToArray()
    }

    function Refresh-SessionPath {
        $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
        $user = [Environment]::GetEnvironmentVariable('Path', 'User')
        $parts = @()
        if ($machine) { $parts += $machine }
        if ($user) { $parts += $user }
        if ($parts.Count -gt 0) {
            $env:Path = ($parts -join ';')
        }
    }

    function Add-UserPathEntry([string]$Dir) {
        if (-not (Test-Path -LiteralPath $Dir)) { return }
        $current = [Environment]::GetEnvironmentVariable('Path', 'User')
        $entries = @()
        if ($current) { $entries = $current -split ';' | Where-Object { $_ } }
        if ($entries -notcontains $Dir) {
            $updated = (@($entries) + $Dir) -join ';'
            [Environment]::SetEnvironmentVariable('Path', $updated, 'User')
        }
        if (($env:Path -split ';') -notcontains $Dir) {
            $env:Path = "$env:Path;$Dir"
        }
    }

    function Install-WingetPackage([string]$Id, [string]$CommandName) {
        if (Get-Command $CommandName -CommandType Application -ErrorAction SilentlyContinue) {
            Write-Host "    [ok] $CommandName already installed" -ForegroundColor DarkGray
            return $true
        }
        $winget = Get-Command winget -CommandType Application -ErrorAction SilentlyContinue
        if (-not $winget) {
            Write-Warning "winget is not available; skipping $Id."
            return $false
        }
        Write-Host "    Installing $Id via winget..." -ForegroundColor Gray
        $prevPref = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        & $winget.Source install --id $Id --exact --source winget --accept-source-agreements --accept-package-agreements --silent | Out-Null
        $code = $LASTEXITCODE
        $ErrorActionPreference = $prevPref
        Refresh-SessionPath
        # 0 = installed, -1978335189 (0x8A15002B) = already up to date
        if ($code -eq 0 -or $code -eq -1978335189) {
            return $true
        }
        Write-Warning "winget install $Id exited with code $code."
        return $false
    }

    function Install-StarshipPortable {
        $destDir = Join-Path $localAppDataDir 'Programs\starship'
        $exePath = Join-Path $destDir 'starship.exe'
        if (Test-Path -LiteralPath $exePath) {
            Add-UserPathEntry $destDir
            return $true
        }
        Write-Host "    Falling back to portable Starship release..." -ForegroundColor Gray
        $dlTemp = Join-Path ([IO.Path]::GetTempPath()) "lbh-starship-$([guid]::NewGuid().ToString('N'))"
        try {
            New-Item -ItemType Directory -Path $dlTemp -Force | Out-Null
            New-Item -ItemType Directory -Path $destDir -Force | Out-Null
            $zip = Join-Path $dlTemp 'starship.zip'
            Invoke-WebRequest -UseBasicParsing -Uri $starshipZipUrl -OutFile $zip
            Expand-Archive -LiteralPath $zip -DestinationPath $destDir -Force
            Add-UserPathEntry $destDir
            return (Test-Path -LiteralPath $exePath)
        } finally {
            Remove-Item -LiteralPath $dlTemp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    function Install-MapleMonoNF {
        $userFontDir = Join-Path $localAppDataDir 'Microsoft\Windows\Fonts'
        $sysFontDir = Join-Path $env:WINDIR 'Fonts'
        if ((Test-Path -LiteralPath (Join-Path $userFontDir 'MapleMono-NF-Regular.ttf')) -or
            (Test-Path -LiteralPath (Join-Path $sysFontDir 'MapleMono-NF-Regular.ttf'))) {
            Write-Host "    [ok] Maple Mono NF already installed" -ForegroundColor DarkGray
            return
        }

        Write-Step "Installing Maple Mono NF font (per-user)..."
        $fontTemp = Join-Path ([IO.Path]::GetTempPath()) "lbh-font-$([guid]::NewGuid().ToString('N'))"
        try {
            New-Item -ItemType Directory -Path $fontTemp -Force | Out-Null
            New-Item -ItemType Directory -Path $userFontDir -Force | Out-Null
            $zip = Join-Path $fontTemp 'MapleMono-NF.zip'
            Invoke-WebRequest -UseBasicParsing -Uri $mapleFontUrl -OutFile $zip
            Expand-Archive -LiteralPath $zip -DestinationPath $fontTemp -Force

            $regPath = 'HKCU:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts'
            if (-not (Test-Path -LiteralPath $regPath)) {
                New-Item -Path $regPath -Force | Out-Null
            }

            if (-not ('LbhFontApi' -as [type])) {
                Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class LbhFontApi {
    [DllImport("gdi32.dll", CharSet = CharSet.Unicode)]
    public static extern int AddFontResourceW(string lpFileName);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr SendMessageTimeoutW(IntPtr hWnd, uint Msg, UIntPtr wParam, IntPtr lParam, uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
}
"@
            }

            $ttfs = @(Get-ChildItem -Path $fontTemp -Filter '*.ttf' -Recurse)
            foreach ($ttf in $ttfs) {
                $dest = Join-Path $userFontDir $ttf.Name
                Copy-Item -LiteralPath $ttf.FullName -Destination $dest -Force
                $regName = "$($ttf.BaseName) (TrueType)"
                New-ItemProperty -Path $regPath -Name $regName -Value $dest -PropertyType String -Force | Out-Null
                [void][LbhFontApi]::AddFontResourceW($dest)
            }

            $res = [UIntPtr]::Zero
            [void][LbhFontApi]::SendMessageTimeoutW([IntPtr]0xFFFF, 0x001D, [UIntPtr]::Zero, [IntPtr]::Zero, 2, 1000, [ref]$res)
            Write-Host "    Installed $($ttfs.Count) Maple Mono NF font files." -ForegroundColor Green
        } finally {
            Remove-Item -LiteralPath $fontTemp -Recurse -Force -ErrorAction SilentlyContinue
        }
    }

    # 1. Obtain config source (local clone or GitHub archive)
    $tempRoot = $null
    try {
        $configRoot = $null
        if ($PSScriptRoot) {
            $localCfg = Join-Path $PSScriptRoot 'config'
            if (Test-Path -LiteralPath (Join-Path $localCfg 'terminal\last-bus-home.json')) {
                $configRoot = $localCfg
            }
        }
        if (-not $configRoot) {
            Write-Step "Downloading Last Bus Home configs..."
            $tempRoot = Join-Path ([IO.Path]::GetTempPath()) "last-bus-home-$([guid]::NewGuid().ToString('N'))"
            New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null
            $archive = Join-Path $tempRoot 'repo.zip'
            Invoke-WebRequest -UseBasicParsing -Uri "$repoUrl/archive/refs/heads/main.zip" -OutFile $archive
            Expand-Archive -LiteralPath $archive -DestinationPath $tempRoot -Force
            $configRoot = Join-Path $tempRoot 'last-bus-home-main\config'
        }

        # 2. Install CLI tools
        if (-not $SkipApps) {
            Write-Step "Installing CLI tools..."
            [void](Install-WingetPackage -Id 'Microsoft.PowerShell' -CommandName 'pwsh')
            if (-not (Get-Command starship -CommandType Application -ErrorAction SilentlyContinue)) {
                $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
                if ($isAdmin) {
                    $starshipOk = Install-WingetPackage -Id 'Starship.Starship' -CommandName 'starship'
                    if (-not $starshipOk) { [void](Install-StarshipPortable) }
                } else {
                    # Official portable Starship binary avoids an unnecessary UAC prompt in normal PowerShell
                    [void](Install-StarshipPortable)
                }
            } else {
                Write-Host "    [ok] starship already installed" -ForegroundColor DarkGray
            }
            if (-not $CoreOnly) {
                [void](Install-WingetPackage -Id 'sxyazi.yazi' -CommandName 'yazi')
                [void](Install-WingetPackage -Id 'JesseDuffield.lazygit' -CommandName 'lazygit')
                [void](Install-WingetPackage -Id 'karlstav.cava' -CommandName 'cava')
            }
        }

        # 3. Install Maple Mono NF font
        if (-not $SkipFont) {
            Install-MapleMonoNF
        }

        # 4. PowerShell 7 profile + hypr-ui.ps1 + Starship configs
        Write-Step "Applying PowerShell 7 & Starship configs..."
        $psProfileDir = Join-Path $docsDir 'PowerShell'
        Backup-AndCopy (Join-Path $configRoot 'powershell\hypr-ui.ps1') (Join-Path $psProfileDir 'hypr-ui.ps1')
        Backup-AndCopy (Join-Path $configRoot 'powershell\Microsoft.PowerShell_profile.ps1') (Join-Path $psProfileDir 'Microsoft.PowerShell_profile.ps1')

        $starshipDir = Join-Path $homeDir '.config'
        Backup-AndCopy (Join-Path $configRoot 'starship\starship.toml') (Join-Path $starshipDir 'starship.toml')
        Backup-AndCopy (Join-Path $configRoot 'starship\starship-plain.toml') (Join-Path $starshipDir 'starship-plain.toml')
        $staleCache = Join-Path $starshipDir '.starship-init.ps1'
        if (Test-Path -LiteralPath $staleCache) {
            Remove-Item -LiteralPath $staleCache -Force -ErrorAction SilentlyContinue
        }

        if (-not $isSandbox) {
            try { Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force -ErrorAction SilentlyContinue } catch {}
        }

        # 5. Merge Windows Terminal settings.json safely
        Write-Step "Applying Windows Terminal 'Last Bus Home' theme..."
        $wtStateDir = Join-Path $localAppDataDir 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState'
        if (-not (Test-Path -LiteralPath $wtStateDir)) {
            $wtPreviewDir = Join-Path $localAppDataDir 'Packages\Microsoft.WindowsTerminalPreview_8wekyb3d8bbwe\LocalState'
            if (Test-Path -LiteralPath $wtPreviewDir) {
                $wtStateDir = $wtPreviewDir
            } else {
                New-Item -ItemType Directory -Path $wtStateDir -Force | Out-Null
            }
        }

        $wtSettingsPath = Join-Path $wtStateDir 'settings.json'
        $overlay = Get-Content -LiteralPath (Join-Path $configRoot 'terminal\last-bus-home.json') -Raw -Encoding UTF8 | ConvertFrom-Json

        if (Test-Path -LiteralPath $wtSettingsPath) {
            Copy-Item -LiteralPath $wtSettingsPath -Destination "$wtSettingsPath.bak.$timestamp" -Force
            $rawLines = Get-Content -LiteralPath $wtSettingsPath -Encoding UTF8 | Where-Object { $_ -notmatch '^\s*//' }
            $wt = ($rawLines -join "`n") | ConvertFrom-Json
        } else {
            $wt = [pscustomobject]@{
                '$help'   = 'https://aka.ms/terminal-documentation'
                '$schema' = 'https://aka.ms/terminal-profiles-schema'
                profiles  = [pscustomobject]@{
                    defaults = [pscustomobject]@{}
                    list     = @()
                }
                schemes   = @()
                themes    = @()
                actions   = @()
                keybindings = @()
            }
        }

        # Ensure container properties exist
        if ($wt.PSObject.Properties.Match('profiles').Count -eq 0 -or $null -eq $wt.profiles) {
            Set-JsonProp $wt 'profiles' ([pscustomobject]@{ defaults = [pscustomobject]@{}; list = @() })
        }
        if ($wt.profiles.PSObject.Properties.Match('defaults').Count -eq 0 -or $null -eq $wt.profiles.defaults) {
            Set-JsonProp $wt.profiles 'defaults' ([pscustomobject]@{})
        }
        if ($wt.profiles.PSObject.Properties.Match('list').Count -eq 0 -or $null -eq $wt.profiles.list) {
            Set-JsonProp $wt.profiles 'list' @()
        }

        # Top-level window/focus styling
        Set-JsonProp $wt 'theme' 'Last Bus Home'
        Set-JsonProp $wt 'launchMode' 'focus'
        Set-JsonProp $wt 'alwaysShowTabs' $false
        Set-JsonProp $wt 'showTabsInTitlebar' $true
        Set-JsonProp $wt 'useAcrylicInTabRow' $true
        Set-JsonProp $wt.profiles.defaults 'antialiasingMode' 'grayscale'
        Set-JsonProp $wt.profiles.defaults 'cursorShape' 'bar'
        Set-JsonProp $wt.profiles.defaults 'intenseTextStyle' 'all'
        Set-JsonProp $wt.profiles.defaults 'scrollbarState' 'hidden'

        # Upsert scheme & theme
        $existingSchemes = if ($wt.PSObject.Properties.Match('schemes').Count -gt 0) { @($wt.schemes) } else { @() }
        Set-JsonProp $wt 'schemes' (Upsert-ArrayByKey -Items $existingSchemes -KeyName 'name' -NewItem $overlay.scheme)

        $existingThemes = if ($wt.PSObject.Properties.Match('themes').Count -gt 0) { @($wt.themes) } else { @() }
        Set-JsonProp $wt 'themes' (Upsert-ArrayByKey -Items $existingThemes -KeyName 'name' -NewItem $overlay.theme)

        # Upsert Hyprland-style pane actions & keybindings
        $existingActions = if ($wt.PSObject.Properties.Match('actions').Count -gt 0) { @($wt.actions) } else { @() }
        foreach ($act in $overlay.actions) {
            $existingActions = Upsert-ArrayByKey -Items $existingActions -KeyName 'id' -NewItem $act
        }
        Set-JsonProp $wt 'actions' $existingActions

        $existingKeys = if ($wt.PSObject.Properties.Match('keybindings').Count -gt 0) { @($wt.keybindings) } else { @() }
        foreach ($kb in $overlay.keybindings) {
            $existingKeys = Upsert-ArrayByKey -Items $existingKeys -KeyName 'id' -NewItem $kb
        }
        Set-JsonProp $wt 'keybindings' $existingKeys

        # Update or add PowerShell 7 profile and set it as default
        $pwshProfile = $null
        foreach ($prof in @($wt.profiles.list)) {
            if ($null -eq $prof) { continue }
            $pGuid = if ($prof.PSObject.Properties.Match('guid').Count -gt 0) { $prof.guid } else { '' }
            $pSrc = if ($prof.PSObject.Properties.Match('source').Count -gt 0) { $prof.source } else { '' }
            if ($pGuid -eq $overlay.profile.guid -or $pSrc -eq 'Windows.Terminal.PowershellCore') {
                $pwshProfile = $prof
                break
            }
        }

        if ($null -eq $pwshProfile) {
            $pwshProfile = $overlay.profile
            Set-JsonProp $pwshProfile 'commandline' 'pwsh.exe -NoLogo'
            $newList = @($wt.profiles.list) + @($pwshProfile)
            Set-JsonProp $wt.profiles 'list' $newList
        } else {
            Set-JsonProp $pwshProfile 'colorScheme' 'Last Bus Home'
            Set-JsonProp $pwshProfile 'cursorShape' 'bar'
            Set-JsonProp $pwshProfile 'opacity' 74
            Set-JsonProp $pwshProfile 'useAcrylic' $false
            Set-JsonProp $pwshProfile 'padding' '18, 18, 16, 16'
            Set-JsonProp $pwshProfile 'scrollbarState' 'hidden'
            Set-JsonProp $pwshProfile 'font' $overlay.profile.font
            Set-JsonProp $pwshProfile 'commandline' 'pwsh.exe -NoLogo'
        }
        Set-JsonProp $wt 'defaultProfile' $pwshProfile.guid

        $jsonOut = $wt | ConvertTo-Json -Depth 20
        [System.IO.File]::WriteAllText($wtSettingsPath, $jsonOut, [System.Text.UTF8Encoding]::new($false))

        # 6. Optional CLI tool themes (CAVA, Yazi, Lazygit)
        if (-not $CoreOnly) {
            Write-Step "Applying CAVA, Yazi & Lazygit themes..."
            Backup-AndCopy (Join-Path $configRoot 'cava\config') (Join-Path $homeDir '.config\cava\config')
            Backup-AndCopy (Join-Path $configRoot 'yazi\yazi.toml') (Join-Path $appDataDir 'yazi\config\yazi.toml')
            Backup-AndCopy (Join-Path $configRoot 'yazi\theme.toml') (Join-Path $appDataDir 'yazi\config\theme.toml')
            Backup-AndCopy (Join-Path $configRoot 'lazygit\config.yml') (Join-Path $localAppDataDir 'lazygit\config.yml')
        }

        # 7. Optional desktop presets (MotionWM + Caelestia Win)
        if ($WithDesktop) {
            Write-Step "Applying MotionWM & Caelestia Win 'Last Bus Home' presets..."
            $caelestiaExe = $null
            $runningBar = Get-Process -Name 'caelestia-shell' -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($runningBar -and $runningBar.Path) {
                $caelestiaExe = $runningBar.Path
            } else {
                foreach ($cand in @(
                    'C:\Apps\caelestia-win\caelestia-shell.exe',
                    (Join-Path $localAppDataDir 'Programs\caelestia-win\caelestia-shell.exe'),
                    (Join-Path $homeDir 'caelestia-win\caelestia-shell.exe')
                )) {
                    if (Test-Path -LiteralPath $cand) { $caelestiaExe = $cand; break }
                }
            }

            $mwmDest = Join-Path $appDataDir 'MotionWM\config.toml'
            Backup-AndCopy (Join-Path $configRoot 'motionwm\config.toml') $mwmDest
            if ($caelestiaExe) {
                $mwmText = [System.IO.File]::ReadAllText($mwmDest, [System.Text.UTF8Encoding]::new($false))
                $mwmText = $mwmText.Replace("C:\Apps\caelestia-win\caelestia-shell.exe", $caelestiaExe)
                [System.IO.File]::WriteAllText($mwmDest, $mwmText, [System.Text.UTF8Encoding]::new($false))
            }

            $caeDest = Join-Path $appDataDir 'caelestia-win\config.toml'
            Backup-AndCopy (Join-Path $configRoot 'caelestia\config.toml') $caeDest
            $caeText = [System.IO.File]::ReadAllText($caeDest, [System.Text.UTF8Encoding]::new($false))
            $safeName = if ($env:USERNAME) { $env:USERNAME.Replace('"', '') } else { 'user' }
            $caeText = $caeText.Replace('__USERNAME__', $safeName)
            [System.IO.File]::WriteAllText($caeDest, $caeText, [System.Text.UTF8Encoding]::new($false))
        }

        Write-Host ""
        Write-Host "Done! Close and reopen Windows Terminal to see the Last Bus Home setup." -ForegroundColor Green
        if ($WithDesktop) {
            Write-Host "Restart MotionWM once to activate [bar_compat] workspace sync (use Alt+Shift+O for other config reloads)." -ForegroundColor Cyan
        }
        Write-Host "Type 'hypr-help' inside PowerShell 7 for pane shortcuts and commands." -ForegroundColor DarkGray
    }
    finally {
        if ($tempRoot -and (Test-Path -LiteralPath $tempRoot)) {
            Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
        }
    }
}
