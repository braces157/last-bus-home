# Last Bus Home UI for PowerShell 7
# Matches the night wallpaper, the bar and the Windows Terminal scheme "Last Bus Home"

$script:HasNerdFont = [bool](
    $env:WT_SESSION -or
    ($env:TERM_PROGRAM -in @('vscode', 'WezTerm', 'Alacritty', 'Hyper', 'iTerm.app', 'ghostty', 'kitty'))
)

if (-not $script:HasNerdFont) {
    $plainCfg = Join-Path $HOME '.config\starship-plain.toml'
    if (Test-Path $plainCfg) {
        $env:STARSHIP_CONFIG = $plainCfg
    }
} else {
    $nfCfg = Join-Path $HOME '.config\starship.toml'
    if (Test-Path $nfCfg) {
        $env:STARSHIP_CONFIG = $nfCfg
    }
}

$script:HyprPalette = @{
    Base    = '10;18;32'
    Surface = '20;33;54'
    Raised  = '24;39;64'
    Line    = '52;73;107'
    Ink     = '219;231;248'
    Muted   = '131;153;189'
    Accent  = '143;196;255'
    Cyan    = '134;226;238'
    Mauve   = '255;159;180'
    Mint    = '255;214;154'
    Amber   = '255;217;155'
    Coral   = '255;159;180'
    Lilac   = '199;178;218'
}

function script:Fg([string]$rgb, [string]$text) {
    return "`e[38;2;${rgb}m${text}`e[0m"
}

function script:FgBold([string]$rgb, [string]$text) {
    return "`e[1;38;2;${rgb}m${text}`e[0m"
}

function script:Format-HyprBar {
    param(
        [double]$Percent,
        [int]$Width = 12,
        [string]$FillRgb = $script:HyprPalette.Accent
    )
    $clamped = [math]::Max(0, [math]::Min(100, $Percent))
    $filled = [int][math]::Round(($clamped / 100.0) * $Width)
    $empty = $Width - $filled
    $barFill = if ($filled -gt 0) { "`e[38;2;${FillRgb}m" + ('━' * $filled) } else { '' }
    $barEmpty = if ($empty -gt 0) { "`e[38;2;$($script:HyprPalette.Line)m" + ('━' * $empty) } else { '' }
    return "${barFill}${barEmpty}`e[0m"
}

function script:Get-MotionMascot {
    # Each terminal cell holds two pixels. Dots leave the terminal background visible.
    $colors = @{
        k = '42;64;102';   v = '77;141;198';  l = $script:HyprPalette.Accent
        h = '218;247;255'; w = '255;250;255'; c = $script:HyprPalette.Cyan
        r = '255;128;159'; p = '255;184;193'; y = '255;219;137'
        s = '255;229;215'; t = '245;189;170'; m = '176;78;121'
        d = '53;40;67';    b = '84;139;201'
    }
    $pixels = @(
        '...kkk...........kkk...'
        '...klhkk..kkk..kkhlk...'
        '...khplkkkhhhkkklphk...'
        '...klrpkhhlllhhkprlk...'
        '...klvkhllllllllhkvk...'
        '..kklhllllllllllllkkk..'
        '..klhlllhlllhllllrrkrrk'
        '.klhlhhlllhlllhhlrpyprk'
        '.klhlllllvlllvlvlrrkrrk'
        '.klllvklvvtklvvtvlvllk.'
        '.klvlktvttstvtsstklvlk.'
        '.klvkdddddsssdddddkvlk.'
        '.kllksdwdsssssdwdskllk.'
        '.klvksdbbsssssbbdskvlk.'
        '.klvksdccsssssccdskvlk.'
        '.kllvkrpssmsmssprkvllk.'
        '.klvlvkssssmsssskvlvlk.'
        '.klkvvlkktttttkklvvklk.'
        '.kv.kvkwwkssskwwkvk.vk.'
        '..k..kkbbrryrrbbkk..k..'
    )

    for ($y = 0; $y -lt $pixels.Count; $y += 2) {
        $line = ''
        for ($x = 0; $x -lt $pixels[0].Length; $x++) {
            $top = $colors[[string]$pixels[$y][$x]]
            $bottom = $colors[[string]$pixels[$y + 1][$x]]
            if ($top -and $bottom) {
                $line += "`e[38;2;$top;48;2;${bottom}m▀`e[0m"
            } elseif ($top) {
                $line += "`e[38;2;${top}m▀`e[0m"
            } elseif ($bottom) {
                $line += "`e[38;2;${bottom}m▄`e[0m"
            } else {
                $line += ' '
            }
        }
        $line
    }
}

function Show-HyprFetch {
    <#
    .SYNOPSIS
        Displays a MotionWM Midnight system card in the terminal.
    #>
    [CmdletBinding()]
    param()

    $p = $script:HyprPalette
    $width = if ([Console]::IsOutputRedirected) { 100 } else { [Console]::WindowWidth }
    $height = if ([Console]::IsOutputRedirected) { 30 } else { [Console]::WindowHeight }
    $compact = $width -lt 79 -or $height -lt 16
    $small = $width -lt 45 -or $height -lt 16

    # Fast RAM lookup via Microsoft.VisualBasic (<40ms)
    $memStr = 'N/A'
    $memSummary = 'N/A'
    try {
        Add-Type -AssemblyName Microsoft.VisualBasic -ErrorAction SilentlyContinue
        $ci = [Microsoft.VisualBasic.Devices.ComputerInfo]::new()
        $totBytes = [double]$ci.TotalPhysicalMemory
        $availBytes = [double]$ci.AvailablePhysicalMemory
        $usedBytes = $totBytes - $availBytes
        $totGb = [math]::Round($totBytes / 1GB, 1)
        $usedGb = [math]::Round($usedBytes / 1GB, 1)
        $memPct = [math]::Round(($usedBytes / $totBytes) * 100, 0)
        $memSummary = "${memPct}%  $usedGb/$totGb GB"
        $memRgb = if ($memPct -ge 85) { $p.Coral } elseif ($memPct -ge 65) { $p.Amber } else { $p.Mint }
        $memBar = Format-HyprBar -Percent $memPct -Width 10 -FillRgb $memRgb
        $memStr = ('{0,-13}' -f "$usedGb/$totGb GB") + "$memBar " + (Fg $memRgb "${memPct}%")
    } catch {}

    # Fast CPU lookup via .NET Registry API
    $cpuName = 'Unknown CPU'
    try {
        $rawCpu = [Microsoft.Win32.Registry]::GetValue(
            'HKEY_LOCAL_MACHINE\HARDWARE\DESCRIPTION\System\CentralProcessor\0',
            'ProcessorNameString',
            ''
        )
        if ($rawCpu) {
            $cpuName = ($rawCpu -replace '\(R\)|\(TM\)|CPU|Processor|with Radeon Graphics', '' -replace '\s+', ' ').Trim()
            if ($cpuName.Length -gt 32) { $cpuName = $cpuName.Substring(0, 29) + '...' }
        }
    } catch {}

    # Fast Disk lookup (<1ms)
    $diskStr = 'N/A'
    $diskSummary = 'N/A'
    try {
        $sysDrive = [System.IO.DriveInfo]::new($env:SystemDrive)
        $dTot = [math]::Round($sysDrive.TotalSize / 1GB, 0)
        $dUsed = [math]::Round(($sysDrive.TotalSize - $sysDrive.AvailableFreeSpace) / 1GB, 0)
        $dPct = [math]::Round((($sysDrive.TotalSize - $sysDrive.AvailableFreeSpace) / $sysDrive.TotalSize) * 100, 0)
        $diskSummary = "${dPct}%  $dUsed/$dTot GB"
        $dBar = Format-HyprBar -Percent $dPct -Width 10 -FillRgb $p.Cyan
        $diskStr = ('{0,-13}' -f "$dUsed/$dTot GB") + "$dBar " + (Fg $p.Cyan "${dPct}%")
    } catch {}

    # Installed MotionWM version (<1ms)
    $wmName = 'MotionWM'
    try {
        $wmVersion = [System.Diagnostics.FileVersionInfo]::GetVersionInfo("$env:LOCALAPPDATA\Programs\MotionWM\motionwm.exe").ProductVersion
        if ($wmVersion) { $wmName = "MotionWM $wmVersion" }
    } catch {}

    # Fast Uptime (<1ms)
    $upSpan = [TimeSpan]::FromMilliseconds([Environment]::TickCount64)
    $upStr = if ($upSpan.Days -gt 0) {
        "{0}d {1}h {2}m" -f $upSpan.Days, $upSpan.Hours, $upSpan.Minutes
    } else {
        "{0}h {1}m" -f $upSpan.Hours, $upSpan.Minutes
    }

    $osBuild = [Environment]::OSVersion.Version.Build
    $osVer = if ($osBuild -ge 22000) { "Windows 11 (Build $osBuild)" } else { "Windows 10 (Build $osBuild)" }
    $termName = if ($env:WT_SESSION) {
        'Windows Terminal'
    } elseif ($env:TERM_PROGRAM -eq 'vscode') {
        'IDE Integrated Terminal'
    } elseif ($env:ANTIGRAVITY_CONVERSATION_ID -or $env:ANTIGRAVITY_LS_VERSION) {
        'Antigravity Terminal'
    } elseif ($env:TERM_PROGRAM) {
        $env:TERM_PROGRAM
    } else {
        $Host.Name
    }
    $shellVer = "pwsh $($PSVersionTable.PSVersion) · Starship"
    $userHost = "$($env:USERNAME.ToLowerInvariant())@windows"

    # Leave room for the prompt. Clip plain values before applying color escapes.
    if ($small) {
        $fields = [ordered]@{}
        if ($height -ge 12) {
            $fields['OS'] = $osVer
            $fields['Shell'] = $shellVer
            $fields['Term'] = $termName
        }
        $fields['CPU'] = $cpuName
        $fields['RAM'] = $memSummary
        $fields['Disk'] = $diskSummary
        if ($height -ge 12) { $fields['Up'] = $upStr }
        $room = $width - 8
        if ($room -lt 1) { return }
        foreach ($field in $fields.GetEnumerator()) {
            $value = $field.Value
            if ($value.Length -gt $room) { $value = $value.Substring(0, $room - 1) + '…' }
            Write-Host ((Fg $p.Accent (' {0,-6}' -f $field.Key)) + (Fg $p.Ink $value))
        }
        return
    }

    # 210x198 Sixel from MotionWM-blue-044_4k.webp for Windows Terminal's 10x20 cells.
    # Original: https://github.com/Mohit-Bhole/fastfetch-stickers/blob/main/images/044.png
    $sixel = $null
    if ($env:WT_SESSION -and $Host.Name -eq 'ConsoleHost' -and -not $compact -and
        -not [Console]::IsOutputRedirected) {
        try {
            $sixel = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'motionwm-blue.sixel')).Trim()
        } catch {
            # Fall back to text art when the sticker is unavailable.
        }
    }

    $swatches = @(
        (Fg $p.Coral  '● ')
        (Fg $p.Amber  '● ')
        (Fg $p.Mint   '● ')
        (Fg $p.Cyan   '● ')
        (Fg $p.Accent '● ')
        (Fg $p.Mauve  '● ')
        (Fg $p.Ink    '● ')
        (Fg $p.Muted  '●')
    ) -join ''

    $icons = if ($script:HasNerdFont) {
        @{
            User   = '󰌽 '
            Os     = '󰍹 '
            Shell  = ' '
            Term   = '󰖲 '
            Cpu    = '󰻠 '
            Ram    = '󰍛 '
            Disk   = '󰋊 '
            Up     = '󰔟 '
            Wm     = '󰕰 '
            Bar    = '󰍜 '
            Colors = ' '
        }
    } else {
        @{
            User   = '◆ '
            Os     = '▪ '
            Shell  = '› '
            Term   = '▪ '
            Cpu    = '▪ '
            Ram    = '▪ '
            Disk   = '▪ '
            Up     = '▪ '
            Wm     = '▪ '
            Bar    = '▪ '
            Colors = '● '
        }
    }

    $dividerWidth = [math]::Min(50, $width - 3)
    $infoLines = @(
        (FgBold $p.Accent "$($icons.User) $userHost") + (Fg $p.Line "  │  ") + (Fg $p.Mauve "not Linux")
        (Fg $p.Line ('─' * $dividerWidth))
        (Fg $p.Accent "$($icons.Os) OS      ") + (Fg $p.Ink $osVer)
        (Fg $p.Cyan   "$($icons.Shell) Shell   ") + (Fg $p.Ink $shellVer)
        (Fg $p.Mauve  "$($icons.Term) Term    ") + (Fg $p.Ink $termName)
        (Fg $p.Mint   "$($icons.Wm) WM      ") + (Fg $p.Ink $wmName)
        (Fg $p.Accent "$($icons.Bar) Bar     ") + (Fg $p.Ink 'Caelestia')
        (Fg $p.Amber  "$($icons.Cpu) CPU     ") + (Fg $p.Ink $cpuName)
        (Fg $p.Accent "$($icons.Ram) RAM     ") + $memStr
        (Fg $p.Cyan   "$($icons.Disk) Disk    ") + $diskStr
        (Fg $p.Mauve  "$($icons.Colors) Colors  ") + $swatches
    )

    Write-Host ""
    if ($compact) {
        foreach ($line in $infoLines) { Write-Host "  $line" }
    } elseif ($sixel) {
        foreach ($line in $infoLines) { Write-Host ((' ' * 28) + $line) }
        # Reserve all rows before drawing so scrolling can't separate the art from the text.
        [Console]::Write("`e7`e[$($infoLines.Count)A`e[3C`eP7;1;0q$sixel`e\`e8")
    } else {
        $artLines = Get-MotionMascot
        for ($i = 0; $i -lt $infoLines.Count; $i++) {
            $art = if ($i -lt $artLines.Count) { $artLines[$i] } else { ' ' * 23 }
            Write-Host "  $art   $($infoLines[$i])"
        }
    }
    Write-Host ""
}

function Show-HyprTree {
    <#
    .SYNOPSIS
        Hyprland-styled directory tree with Nerd Font icons.
    #>
    [CmdletBinding()]
    param(
        [string]$Path = '.',
        [int]$Depth = 2
    )
    $p = $script:HyprPalette
    $dirIcon = if ($script:HasNerdFont) { '󰉋 ' } else { '◆ ' }
    $fileIcon = if ($script:HasNerdFont) { '󰈙 ' } else { '› ' }
    $resolved = (Resolve-Path -Path $Path -ErrorAction Stop).Path
    Write-Host (FgBold $p.Accent "${dirIcon}$resolved")

    function script:Walk-Tree([string]$dir, [string]$prefix, [int]$level, [int]$maxDepth) {
        if ($level -gt $maxDepth) { return }
        $items = @(Get-ChildItem -LiteralPath $dir -ErrorAction SilentlyContinue | Sort-Object @{Expression={$_.PSIsContainer}; Descending=$true}, Name)
        for ($i = 0; $i -lt $items.Count; $i++) {
            $item = $items[$i]
            $isLast = ($i -eq ($items.Count - 1))
            $branch = if ($isLast) { '└── ' } else { '├── ' }
            $nextPrefix = $prefix + $(if ($isLast) { '    ' } else { '│   ' })

            if ($item.PSIsContainer) {
                Write-Host ((Fg $p.Line "$prefix$branch") + (FgBold $p.Accent "${dirIcon}$($item.Name)"))
                Walk-Tree -dir $item.FullName -prefix $nextPrefix -level ($level + 1) -maxDepth $maxDepth
            } else {
                $ext = $item.Extension.ToLowerInvariant()
                $iconColor = switch -Regex ($ext) {
                    '\.(ps1|psm1|psd1)$' { $p.Accent }
                    '\.(ts|tsx|js|jsx)$' { $p.Amber }
                    '\.(py|rs|go)$'      { $p.Mint }
                    '\.(json|yaml|yml|toml)$' { $p.Cyan }
                    '\.(md|txt|log)$'    { $p.Ink }
                    '\.(zip|7z|tar|gz)$' { $p.Coral }
                    default              { $p.Muted }
                }
                Write-Host ((Fg $p.Line "$prefix$branch") + (Fg $iconColor "${fileIcon}$($item.Name)"))
            }
        }
    }

    Walk-Tree -dir $resolved -prefix '' -level 1 -maxDepth $Depth
}

function script:Ensure-TerminalIcons {
    if ($script:HasNerdFont -and -not (Get-Module Terminal-Icons)) {
        Import-Module Terminal-Icons -Global -ErrorAction SilentlyContinue
    }
}

function ll {
    param([string]$Path = '.')
    Ensure-TerminalIcons
    Get-ChildItem -Path $Path | Format-Table -AutoSize Mode, LastWriteTime, Length, Name
}

function la {
    param([string]$Path = '.')
    Ensure-TerminalIcons
    Get-ChildItem -Path $Path -Force | Format-Table -AutoSize Mode, LastWriteTime, Length, Name
}

function Show-HyprHelp {
    $p = $script:HyprPalette
    $helpIcon = if ($script:HasNerdFont) { '󰌌' } else { '◆' }
    Write-Host ""
    Write-Host (FgBold $p.Accent "  $helpIcon MotionWM Midnight Controls")
    Write-Host (Fg $p.Line   "  ────────────────────────────────────────────────────")
    Write-Host ("  " + (Fg $p.Cyan   "Ctrl+Alt+V / S       ") + (Fg $p.Ink "Split pane right / down"))
    Write-Host ("  " + (Fg $p.Cyan   "Ctrl+Alt+W           ") + (Fg $p.Ink "Close active pane"))
    Write-Host ("  " + (Fg $p.Cyan   "Ctrl+Alt+B           ") + (Fg $p.Ink "Toggle top bar (focus mode)"))
    Write-Host ("  " + (Fg $p.Cyan   "Ctrl+Alt+H/J/K/L     ") + (Fg $p.Ink "Focus pane left/down/up/right"))
    Write-Host ("  " + (Fg $p.Cyan   "Ctrl+Alt+Shift+HJKL  ") + (Fg $p.Ink "Resize active pane"))
    Write-Host ("  " + (Fg $p.Mauve  "F2                   ") + (Fg $p.Ink "Toggle PSReadLine List / Inline view"))
    Write-Host ("  " + (Fg $p.Mauve  "Tab                  ") + (Fg $p.Ink "Interactive menu completion"))
    Write-Host ("  " + (Fg $p.Mint   "fetch / ll / la      ") + (Fg $p.Ink "System card / styled file listings"))
    Write-Host ("  " + (Fg $p.Mint   "lt [path] [depth]    ") + (Fg $p.Ink "Color-coded directory tree"))
    Write-Host ""
}

Set-Alias -Name fetch -Value Show-HyprFetch
Set-Alias -Name lt -Value Show-HyprTree
Set-Alias -Name hypr-help -Value Show-HyprHelp

# Interactive console enhancements
if ($Host.Name -eq 'ConsoleHost' -and -not [Console]::IsOutputRedirected) {
    [Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
    [Console]::InputEncoding  = [System.Text.UTF8Encoding]::new($false)

    if ($script:HasNerdFont) {
        # Lazy-load Terminal-Icons on first idle so startup stays instant (~360ms saved)
        $null = Register-EngineEvent -SourceIdentifier PowerShell.OnIdle -MaxTriggerCount 1 -Action {
            if (-not (Get-Module Terminal-Icons)) {
                Import-Module Terminal-Icons -Global -ErrorAction SilentlyContinue
            }
        }
    }

    if (-not (Get-Module PSReadLine)) {
        Import-Module PSReadLine -ErrorAction SilentlyContinue
    }
    $inlineAtStartup = $env:WT_SESSION -and ([Console]::WindowWidth -lt 50 -or [Console]::WindowHeight -lt 5)
    if (Get-Module PSReadLine) {
        $p = $script:HyprPalette
        Set-PSReadLineOption -EditMode Windows
        Set-PSReadLineOption -PredictionSource HistoryAndPlugin
        # ListView emits a multi-line warning when a pane starts below 50x5.
        if ($inlineAtStartup) {
            Set-PSReadLineOption -PredictionViewStyle InlineView
        } else {
            Set-PSReadLineOption -PredictionViewStyle ListView
        }
        Set-PSReadLineOption -HistoryNoDuplicates:$true
        Set-PSReadLineOption -MaximumHistoryCount 10000
        Set-PSReadLineOption -BellStyle None
        Set-PSReadLineOption -Colors @{
            Command                = "`e[38;2;$($p.Mint)m"
            Parameter              = "`e[38;2;$($p.Accent)m"
            Operator               = "`e[38;2;$($p.Lilac)m"
            Variable               = "`e[38;2;$($p.Cyan)m"
            String                 = "`e[38;2;$($p.Amber)m"
            Number                 = "`e[38;2;$($p.Lilac)m"
            Type                   = "`e[38;2;$($p.Cyan)m"
            Comment                = "`e[38;2;$($p.Muted)m"
            Keyword                = "`e[38;2;$($p.Coral)m"
            Error                  = "`e[38;2;$($p.Coral)m"
            InlinePrediction       = "`e[38;2;92;113;148m"
            ListPrediction         = "`e[38;2;$($p.Accent)m"
            ListPredictionSelected = "`e[38;2;219;231;248;48;2;24;39;64m"
            Selection              = "`e[48;2;52;73;107m"
        }

        Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
        Set-PSReadLineKeyHandler -Key UpArrow -Function HistorySearchBackward
        Set-PSReadLineKeyHandler -Key DownArrow -Function HistorySearchForward
        Set-PSReadLineKeyHandler -Key F2 -Function SwitchPredictionView
        Set-PSReadLineKeyHandler -Key Ctrl+Backspace -Function BackwardKillWord
    }

    # Update Windows Terminal tab title cleanly
    function Invoke-Starship-PreCommand {
        $folder = Split-Path -Leaf (Get-Location).Path
        if (-not $folder) { $folder = (Get-Location).Path }
        $tabIcon = if ($script:HasNerdFont) { '󰉋 ' } else { '' }
        $Host.UI.RawUI.WindowTitle = "${tabIcon}$folder"
    }

    # Only the first, empty prompt in a fresh Windows Terminal pane owns the viewport.
    $startupArgs = [Environment]::GetCommandLineArgs() | Select-Object -Skip 1
    $watchCard = $env:WT_SESSION -and (Get-Module PSReadLine) -and
        [Console]::CursorTop -eq 0 -and [Console]::CursorLeft -eq 0 -and
        -not ($startupArgs | Where-Object { $_ -notin '-NoLogo', '-NoExit' })
    $cardSize = @{
        Width = [Console]::WindowWidth
        Height = [Console]::WindowHeight
        RestoreList = $inlineAtStartup
    }
    Show-HyprFetch
    if ($watchCard) {
        Register-EngineEvent -SourceIdentifier PowerShell.OnIdle -SupportEvent -Action {
            if (Get-History -Count 1) {
                Unregister-Event -SubscriptionId $eventSubscriber.SubscriptionId -Force
                return
            }
            $width = [Console]::WindowWidth
            $height = [Console]::WindowHeight
            if ($width -eq $cardSize.Width -and $height -eq $cardSize.Height) { return }
            $line = ''
            $cursor = 0
            [Microsoft.PowerShell.PSConsoleReadLine]::GetBufferState([ref]$line, [ref]$cursor)
            if ($line.Length -gt 0) { return }

            $cardSize.Width = $width
            $cardSize.Height = $height
            if ($cardSize.RestoreList -and $width -ge 50 -and $height -ge 5) {
                Set-PSReadLineOption -PredictionViewStyle ListView
                $cardSize.RestoreList = $false
            }
            # Clear the visible pane only. Let PSReadLine reposition its own input line.
            [Console]::Write("`e[H`e[J")
            Show-HyprFetch
            [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt($null, [Console]::CursorTop)
        }.GetNewClosure()
    }
}
