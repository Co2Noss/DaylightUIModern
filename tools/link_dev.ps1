# Puts this repo into the game as one AddOns folder. The repo lives OUTSIDE
# the game folder: Battle.net can't update WoW while a dev tool has files open
# inside it. Modules ship inside DaylightUI.toc, so only one junction is needed:
#     AddOns\DaylightUI -> <repo>
# Run once per PC, and again after adding a module, from anywhere:
#
#     powershell -ExecutionPolicy Bypass -File tools\link_dev.ps1
#
# The game folder: -Game, else $env:WOW_RETAIL, else the usual retail install.
# For PTR, pass -Game '...\_ptr_'. Safe to run again: a right junction is left
# alone, a stale one is remade. Old DaylightUI_* junctions from the multi-addon
# layout are removed. The junctions are outside the repo, so git never sees them.

param([string]$Game = $(if ($env:WOW_RETAIL) { $env:WOW_RETAIL } else { "C:\Program Files (x86)\World of Warcraft\_retail_" }))

$ErrorActionPreference = "Stop"
$repo = Split-Path -Parent $PSScriptRoot
$addons = Join-Path $Game "Interface\AddOns"
if (-not (Test-Path -LiteralPath $addons)) {
    Write-Error "No AddOns folder at $addons. Pass the game folder: -Game 'D:\World of Warcraft\_retail_'"
    exit 1
}

function Link($name, $target) {
    $link = Join-Path $addons $name
    $item = Get-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue
    if ($item) {
        if ($item.LinkType -ne "Junction") {
            if ($item.FullName.TrimEnd("\") -eq $target.TrimEnd("\")) {
                Write-Output "Skipped: $link is the repo itself (move it out first: DaylightMogul's tools\move_out_of_game.ps1)"
                return
            }
            Write-Error "$link is a real folder, not a junction. Move it away, then run this again."
            exit 1
        }
        if (@($item.Target)[0].TrimEnd("\") -eq $target.TrimEnd("\")) {
            Write-Output "Already linked: $name -> $target"
            return
        }
        cmd /c rmdir "$link" | Out-Null   # removes only the junction, never what it points to
    }
    New-Item -ItemType Junction -Path $link -Target $target | Out-Null
    Write-Output "Linked: $name -> $target"
}

function Unlink($name) {
    $link = Join-Path $addons $name
    $item = Get-Item -LiteralPath $link -Force -ErrorAction SilentlyContinue
    if (-not $item) { return }
    if ($item.LinkType -eq "Junction" -or $item.LinkType -eq "SymbolicLink") {
        cmd /c rmdir "$link" | Out-Null
        Write-Output "Removed old link: $name"
    }
}

Link "DaylightUI" $repo
Get-ChildItem -LiteralPath $addons -Force -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -like "DaylightUI_*" -or $_.Name -eq "DaylightUI Modern"
} | ForEach-Object { Unlink $_.Name }

Write-Output "In game: enable DaylightUI only, then /reload."
