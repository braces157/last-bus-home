# Last Bus Home — Windows 11 Terminal & Desktop Dotfiles

The matching **Windows Terminal + PowerShell 7 + Starship + CAVA + Yazi + Lazygit** setup from the *MotionWM × Caelestia Win* showcase — plus optional matching presets for [MotionWM](https://github.com/braces157/MotionWM) and [Caelestia Win](https://github.com/braces157/caelestia-win).

## Quick Install

Open a normal **PowerShell** window (not Administrator) and run:

```powershell
irm https://raw.githubusercontent.com/braces157/last-bus-home/main/install.ps1 | iex
```

Then close and reopen **Windows Terminal**.

### What it installs & configures
- **Apps (via `winget`, skipped if already installed):** PowerShell 7, Starship, CAVA, Yazi, Lazygit
- **Font (per-user, no admin needed):** [Maple Mono NF](https://github.com/subframe7536/maple-font) (`calt` + `liga` ligatures and Nerd Font icons)
- **Windows Terminal:** `Last Bus Home` clear-glass theme (`74%` opacity, `useAcrylic: false`), hidden scrollbars/tabs in focus mode, and Hyprland-style pane shortcuts (`Ctrl+Alt+V/S/W/B/H/J/K/L`)
- **PowerShell 7:** Starship rounded-pill prompt (`last_bus_home` palette), `PSReadLine` matching colors, and the `fetch` / `lt` / `ll` / `la` / `hypr-help` helpers (`hypr-ui.ps1`)
- **Matching CLI themes:** CAVA 6-stop blue-to-peach gradient, Yazi, and Lazygit

Existing configs are backed up with a `.bak.<timestamp>` suffix before anything is written.

## Options

When running from a cloned/downloaded folder (`.\install.ps1`), or via environment variables with `irm ... | iex`:

| Option | Env var (for `irm \| iex`) | What it does |
| --- | --- | --- |
| `-CoreOnly` | `$env:LBH_CORE_ONLY = '1'` | Skip CAVA, Yazi, and Lazygit (installs Terminal + PowerShell 7 + Starship + Maple Mono NF only) |
| `-SkipApps` | `$env:LBH_SKIP_APPS = '1'` | Skip `winget` app installs; apply font and configs only |
| `-SkipFont` | `$env:LBH_SKIP_FONT = '1'` | Skip downloading Maple Mono NF |
| `-WithDesktop` | `$env:LBH_WITH_DESKTOP = '1'` | Also write matching `Last Bus Home` presets for MotionWM and Caelestia Win (auto-links `bar_compat` if `caelestia-shell.exe` is found) |

Example with desktop presets included:

```powershell
$env:LBH_WITH_DESKTOP = '1'; irm https://raw.githubusercontent.com/braces157/last-bus-home/main/install.ps1 | iex
```

## Full Desktop Stack
1. **Window Manager:** [MotionWM](https://github.com/braces157/MotionWM/releases/latest)
2. **Bar & Dashboard:** [Caelestia Win](https://github.com/braces157/caelestia-win/releases/latest) *(if Windows says `VCRUNTIME140.dll was not found` on a fresh PC, run `winget install Microsoft.VCRedist.2015+.x64`; after adding `caelestia-shell.exe` to MotionWM's `[bar_compat] trusted_clients`, restart MotionWM once to link workspaces)*
3. **Terminal & CLI Tools:** this repo (`last-bus-home`)
4. **Spotify Skin (optional):** [spicetify-caelestia](https://github.com/braces157/spicetify-caelestia)

## Custom Fetch Sticker (Optional)
`fetch` renders a built-in pixel mascot by default. If you want a custom Sixel image in Windows Terminal, place a Sixel file at `Documents\PowerShell\motionwm-blue.sixel` and it will be picked up automatically.
