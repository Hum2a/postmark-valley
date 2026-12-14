# One command to make a playtest zip on Windows.
#
#   .\deploy\playtest.ps1
#
# Builds the Windows game, writes a README (controls and how to send
# feedback), and zips them together under builds\playtest\. It does not
# upload anything.
#
# A hidden GitHub draft (still not public) is optional and needs the
# GitHub CLI:
#
#   .\deploy\playtest.ps1 -Draft
param([switch]$Draft)

$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent (Split-Path -Parent $MyInvocation.MyCommand.Path)
Set-Location $Root

function Die($msg) { Write-Host ""; Write-Host $msg; exit 1 }

$version = "unset"
foreach ($line in Get-Content "project.godot") {
    if ($line -match '^config/version="([^"]*)"') {
        $version = $Matches[1]
        break
    }
}
if ($version -notmatch '^[A-Za-z0-9._+-]+$') {
    Die "The project version '$version' has characters that cannot go in a file name."
}

$commit = "unknown"
try {
    $commit = (git rev-parse --short=12 HEAD).Trim()
    if (-not $commit) { $commit = "unknown" }
} catch {
    $commit = "unknown"
}
$date = (Get-Date).ToUniversalTime().ToString("yyyy-MM-dd")
$stamp = "$version-$commit"

Write-Host "Building the Windows game (Godot 4.7.2)..."
& .\build.ps1 windows
if ($LASTEXITCODE -ne 0) { Die "The Windows build failed." }

$exe = Join-Path $Root "builds\windows\postmark-valley.exe"
if (-not (Test-Path $exe)) { Die "The Windows build did not produce $exe." }

$stage = Join-Path $Root "builds\playtest\stage"
if (Test-Path $stage) { Remove-Item -Recurse -Force $stage }
New-Item -ItemType Directory -Force -Path $stage | Out-Null
Copy-Item $exe (Join-Path $stage "postmark-valley.exe")

$readme = Get-Content "deploy\playtest-readme.txt" -Raw
$readme = $readme.Replace("@VERSION@", $version).Replace("@COMMIT@", $commit).Replace("@DATE@", $date)
Set-Content -Path (Join-Path $stage "README.txt") -Value $readme -Encoding utf8

$zip = Join-Path $Root "builds\playtest\postmark-valley-playtest-$stamp.zip"
if (Test-Path $zip) { Remove-Item -Force $zip }
Compress-Archive -Path (Join-Path $stage "postmark-valley.exe"), (Join-Path $stage "README.txt") -DestinationPath $zip
Remove-Item -Recurse -Force $stage

Write-Host ""
Write-Host "Playtest zip: $zip"
Write-Host "Send that file to testers. It is not uploaded anywhere."

if ($Draft) {
    if (-not (Get-Command gh -ErrorAction SilentlyContinue)) {
        Die "gh (GitHub CLI) is not installed, so no draft release was created. The zip above is still ready."
    }
    $tag = "playtest-$stamp"
    $notes = New-TemporaryFile
    Set-Content -Path $notes -Value $readme -Encoding utf8
    Write-Host "Creating a GitHub draft release $tag (not published)..."
    gh release create $tag $zip --draft --title "Playtest $version ($commit)" --notes-file $notes
    if ($LASTEXITCODE -ne 0) { Die "The draft release was not created. The zip above is still ready." }
    Remove-Item -Force $notes
    Write-Host "Draft only. It stays hidden until someone presses Publish on GitHub."
}
