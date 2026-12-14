# Postmark Valley - one-command test + build (Windows).
#
# Usage (in PowerShell, from the repo folder):
#   .\build.ps1            run the autotest, then build Windows + Linux
#   .\build.ps1 test       run the autotest only
#   .\build.ps1 windows    build only builds\windows\postmark-valley.exe
#   .\build.ps1 linux      build only builds\linux\postmark-valley.x86_64
#   .\build.ps1 web        build only builds\web\ (playable in a browser)
#
# If PowerShell refuses to run the script, use build.bat instead, or run:
#   powershell -ExecutionPolicy Bypass -File .\build.ps1
#
# Needs Godot 4.7.2 stable, Standard build (not .NET), with the matching
# 4.7.2 export templates installed. If Godot isn't on your PATH, point
# the GODOT variable at it, e.g.:
#   $env:GODOT = "C:\Users\you\Downloads\Godot_v4.7.2-stable_win64.exe"; .\build.ps1
param([string]$Want = "all")
$ErrorActionPreference = "Continue"
$Root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $Root

function Die($msg) { Write-Host ""; Write-Host $msg; exit 1 }

# --- Find Godot -------------------------------------------------------------
$GodotBin = $null
if ($env:GODOT -and (Test-Path $env:GODOT)) {
    $GodotBin = $env:GODOT
} elseif (Get-Command godot -ErrorAction SilentlyContinue) {
    $GodotBin = (Get-Command godot).Source
} else {
    $candidates = @(
        ".\Godot_v4.7.2-stable_win64.exe",
        "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64.exe",
        "$env:USERPROFILE\Desktop\Godot_v4.7.2-stable_win64.exe"
    )
    foreach ($c in $candidates) {
        if (Test-Path $c) { $GodotBin = (Resolve-Path $c).Path; break }
    }
    if (-not $GodotBin) {
        $found = Get-ChildItem "$env:USERPROFILE\Downloads" -Filter "Godot_v4.7.2-stable_win64*.exe" -ErrorAction SilentlyContinue |
                 Select-Object -First 1
        if ($found) { $GodotBin = $found.FullName }
    }
}

if (-not $GodotBin) {
    Die @"
Godot wasn't found, so nothing was built.

Postmark Valley needs Godot 4.7.2 stable, Standard build (not .NET):
  1. Download Godot_v4.7.2-stable_win64.exe.zip from
     https://godotengine.org/download/archive/4.7.2-stable/
  2. Unzip it - there's no installer. The .exe inside is Godot.
  3. Either put that .exe on your PATH as 'godot', drop it in this repo
     folder, leave it in Downloads, or tell this script where it is:
       `$env:GODOT = "C:\path\to\Godot_v4.7.2-stable_win64.exe"; .\build.ps1
"@
}

$Version = (& $GodotBin --version 2>$null | Select-Object -First 1)
Write-Host "Using Godot: $GodotBin ($Version)"
if ($Version -notlike "4.7.2*") {
    Write-Host "Wrong Godot version: $Version. This project is pinned to Godot 4.7.2 stable (see docs/engine-version.md)."
    exit 1
}

# --- Check export templates (only needed for building, not for the test) ----
if ($Want -ne "test") {
    $templates = Join-Path $env:APPDATA "Godot\export_templates\4.7.2.stable"
    if (-not (Test-Path $templates)) {
        Die @"
The Godot 4.7.2 export templates aren't installed, so the game can't be built yet.
(The autotest alone works without them: .\build.ps1 test)

To install them, either:
  - Open the project in Godot, then Editor menu -> Manage Export Templates
    -> Download and Install, or
  - Download Godot_v4.7.2-stable_export_templates.tpz from
    https://godotengine.org/download/archive/4.7.2-stable/
    and install it from that same Manage Export Templates window.

Then run .\build.ps1 again.
"@
    }
}

# --- Import assets (first run on a fresh clone generates the cache) ---------
Write-Host "Importing project assets..."
& $GodotBin --headless --path $Root --import 2>$null | Out-Null

# --- Autotest ---------------------------------------------------------------
if ($Want -eq "all" -or $Want -eq "test") {
    Write-Host "Running the autotest (55 checks, about 20 seconds)..."
    & $GodotBin --headless --path $Root -- --autotest
    if ($LASTEXITCODE -ne 0) {
        Die "The autotest FAILED - see the AUTOTEST lines above. Nothing was built."
    }
    Write-Host "Autotest passed."
    if ($Want -eq "test") { exit 0 }
}

# --- Build ------------------------------------------------------------------
function Build-One($Preset, $Out) {
    $outFull = Join-Path $Root $Out
    New-Item -ItemType Directory -Force -Path (Split-Path $outFull) | Out-Null
    Write-Host "Building $Preset -> $Out ..."
    & $GodotBin --headless --path $Root --export-release $Preset $outFull
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path $outFull)) {
        Die @"
Building $Preset failed - see Godot's messages above.
The usual cause is missing/mismatched export templates: they must be the
4.7.2 templates (Editor -> Manage Export Templates).
"@
    }
    $size = [math]::Round((Get-Item $outFull).Length / 1MB)
    Write-Host "Built $Out (${size}MB)"
}

switch ($Want) {
    "all"     { Build-One "Windows Desktop" "builds\windows\postmark-valley.exe"
                Build-One "Linux" "builds\linux\postmark-valley.x86_64" }
    "windows" { Build-One "Windows Desktop" "builds\windows\postmark-valley.exe" }
    "linux"   { Build-One "Linux" "builds\linux\postmark-valley.x86_64" }
    "web"     { Build-One "Web" "builds\web\index.html"
                Remove-Item "builds\web\*.import" -ErrorAction SilentlyContinue
                if (Get-Command node -ErrorAction SilentlyContinue) {
                    node deploy/stamp-web-version.mjs
                    if ($LASTEXITCODE -ne 0) { Die "The web version stamp failed." }
                } else {
                    Write-Host "Node isn't installed, so this web build has no version stamp."
                    Write-Host "Install Node, then run:  node deploy/stamp-web-version.mjs"
                }
                Write-Host "Play it locally:  python -m http.server -d builds/web 8000"
                Write-Host "then open http://localhost:8000 in a browser." }
    default   { Die "Unknown option '$Want'. Use: .\build.ps1 [all|test|windows|linux|web]" }
}

Write-Host ""
Write-Host "Done. The builds are in the builds\ folder:"
Write-Host "  Windows: builds\windows\postmark-valley.exe  (double-click to play)"
Write-Host "  Linux:   builds\linux\postmark-valley.x86_64"
Write-Host "  Web:     .\build.ps1 web  ->  builds\web\index.html (serve the folder)" 
