##############################################################################
# SteamMT Update Checker (Windows)
#
# This script:
#   1. Compares the local version with the latest version on GitHub
#   2. If a newer version exists, updates this folder
#      (git pull when it is a git clone, otherwise downloads the zip)
#   3. Copies the extension to the installed location used by Chrome
##############################################################################

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

$repo        = "qwe321qwe321qwe321/SteamMT"
$branch      = "main"
$remoteUrl   = "https://raw.githubusercontent.com/$repo/$branch/chrome-extension/manifest.json"
$zipUrl      = "https://github.com/$repo/archive/refs/heads/$branch.zip"

$scriptDir    = Split-Path -Parent $MyInvocation.MyCommand.Definition
$extensionSrc = Join-Path $scriptDir "chrome-extension"
$installDir   = Join-Path $env:LOCALAPPDATA "SteamMT\chrome-extension"

function Get-ManifestVersion($path) {
    if (Test-Path $path) {
        try { return (Get-Content $path -Raw | ConvertFrom-Json).version } catch { }
    }
    return $null
}

function ConvertTo-Version($text) {
    $v = $null
    if ($text -and [version]::TryParse(($text -replace '[^0-9.]', ''), [ref]$v)) { return $v }
    return [version]"0.0"
}

Write-Host ""
Write-Host "========================================" -ForegroundColor Cyan
Write-Host "  SteamMT Update Checker" -ForegroundColor Cyan
Write-Host "========================================" -ForegroundColor Cyan
Write-Host ""

# ---------- Step 1: Versions ----------
Write-Host "[1/3] Checking versions..." -ForegroundColor Yellow

$localVersion     = Get-ManifestVersion (Join-Path $extensionSrc "manifest.json")
$installedVersion = Get-ManifestVersion (Join-Path $installDir "manifest.json")

try {
    $remoteManifest = Invoke-RestMethod -Uri "$remoteUrl`?t=$([DateTimeOffset]::UtcNow.ToUnixTimeSeconds())" -UseBasicParsing
    $remoteVersion = $remoteManifest.version
} catch {
    Write-Host "[ERROR] Could not reach GitHub: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}

Write-Host "      This folder : $(if ($localVersion) { $localVersion } else { '(not found)' })" -ForegroundColor White
Write-Host "      Installed   : $(if ($installedVersion) { $installedVersion } else { '(not installed)' })" -ForegroundColor White
Write-Host "      Latest      : $remoteVersion" -ForegroundColor Green
Write-Host ""

$folderOutdated    = (ConvertTo-Version $remoteVersion) -gt (ConvertTo-Version $localVersion)
$installedOutdated = $installedVersion -and ((ConvertTo-Version $remoteVersion) -gt (ConvertTo-Version $installedVersion))

if (-not $folderOutdated -and -not $installedOutdated) {
    Write-Host "  You are up to date!" -ForegroundColor Green
    Write-Host ""
    exit 0
}

$answer = Read-Host "  A new version ($remoteVersion) is available. Update now? (Y/N)"
if ($answer -notmatch '^[Yy]') {
    Write-Host "  Update cancelled." -ForegroundColor DarkYellow
    exit 0
}
Write-Host ""

# ---------- Step 2: Update this folder ----------
Write-Host "[2/3] Updating files..." -ForegroundColor Yellow

$isGitRepo = (Test-Path (Join-Path $scriptDir ".git")) -and (Get-Command git -ErrorAction SilentlyContinue)

if ($isGitRepo) {
    Write-Host "      Git repository detected, running git pull..." -ForegroundColor White
    Push-Location $scriptDir
    try {
        git pull --ff-only origin $branch
        if ($LASTEXITCODE -ne 0) { throw "git pull failed (local changes or diverged history?)" }
    } catch {
        Write-Host "[ERROR] $_" -ForegroundColor Red
        Write-Host "        Resolve it manually, then run this script again." -ForegroundColor Red
        Pop-Location
        exit 1
    }
    Pop-Location
} else {
    Write-Host "      Downloading latest zip from GitHub..." -ForegroundColor White
    $tempDir = Join-Path $env:TEMP "SteamMT-update-$([guid]::NewGuid())"
    $zipPath = Join-Path $tempDir "SteamMT.zip"
    New-Item -ItemType Directory -Path $tempDir | Out-Null
    try {
        Invoke-WebRequest -Uri $zipUrl -OutFile $zipPath -UseBasicParsing
        Expand-Archive -Path $zipPath -DestinationPath $tempDir -Force
        $extracted = Get-ChildItem $tempDir -Directory | Select-Object -First 1
        if (-not $extracted -or -not (Test-Path (Join-Path $extracted.FullName "chrome-extension\manifest.json"))) {
            throw "Downloaded archive does not look like SteamMT."
        }
        # Replace the extension folder, overwrite the other files (scripts, docs, README...).
        if (Test-Path $extensionSrc) { Remove-Item $extensionSrc -Recurse -Force }
        Copy-Item (Join-Path $extracted.FullName "*") $scriptDir -Recurse -Force
    } catch {
        Write-Host "[ERROR] $_" -ForegroundColor Red
        exit 1
    } finally {
        Remove-Item $tempDir -Recurse -Force -ErrorAction SilentlyContinue
    }
}

Write-Host "      Now at version $(Get-ManifestVersion (Join-Path $extensionSrc 'manifest.json'))" -ForegroundColor Green
Write-Host ""

# ---------- Step 3: Update installed extension ----------
Write-Host "[3/3] Updating installed extension..." -ForegroundColor Yellow

if (Test-Path $installDir) {
    Remove-Item $installDir -Recurse -Force
    Copy-Item $extensionSrc $installDir -Recurse -Force
    Write-Host "      Updated: $installDir" -ForegroundColor Green
    Write-Host ""
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host "  Almost done!" -ForegroundColor Cyan
    Write-Host "========================================" -ForegroundColor Cyan
    Write-Host ""
    Write-Host '  Open chrome://extensions and click the reload button' -ForegroundColor White
    Write-Host '  on the SteamMT card to apply the update.' -ForegroundColor White
} else {
    Write-Host "      Extension is not installed via install.bat." -ForegroundColor DarkYellow
    Write-Host "      If Chrome loads it from this folder, just click reload" -ForegroundColor DarkYellow
    Write-Host "      on the SteamMT card in chrome://extensions." -ForegroundColor DarkYellow
    Write-Host "      Otherwise, run install.bat." -ForegroundColor DarkYellow
}
Write-Host ""
