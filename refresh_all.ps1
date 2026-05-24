# refresh_all.ps1
# One-shot full refresh of the local VulnKB.
# Pulls everything: bulk feeds + NVD CVE 2.0 API (delta) + EPSS API (filtered).
#
# Usage:
#   .\refresh_all.ps1                 # normal incremental refresh
#   .\refresh_all.ps1 -Refresh        # also re-download all cached source files
#   .\refresh_all.ps1 -Clean          # wipe out/ and data/ first (full rebuild)
#   .\refresh_all.ps1 -WindowDays 30  # widen the NVD delta window (default 7)

[CmdletBinding()]
param(
    [switch]$Refresh,
    [switch]$Clean,
    [int]$WindowDays = 7,
    [string]$NvdApiKey = "5de68a2e-c75b-4c2d-b30e-0f3c22b25db3"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $root

Write-Host "==============================================" -ForegroundColor Cyan
Write-Host " VulnKB Local - full refresh" -ForegroundColor Cyan
Write-Host "==============================================" -ForegroundColor Cyan
Write-Host "Root        : $root"
Write-Host "Window days : $WindowDays"
Write-Host "Refresh DL  : $Refresh"
Write-Host "Clean       : $Clean"
Write-Host ""

$env:PYTHONPATH = "src"
$env:NVD_API_KEY = $NvdApiKey

if ($Clean) {
    Write-Host "Cleaning out/ and data/ ..." -ForegroundColor Yellow
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue ".\out"
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue ".\data"
}

Write-Host "Ensuring Python deps ..." -ForegroundColor Yellow
python -m pip install -q -r requirements.txt

$pyArgs = @(
    "-m", "vulnkb_local.run",
    "--all",
    "--nvd-api",
    "--nvd-window-days", "$WindowDays",
    "--epss-source", "api-filter"
)
if ($Refresh) { $pyArgs += "--refresh" }

Write-Host ""
Write-Host ("Running: python " + ($pyArgs -join ' ')) -ForegroundColor Green
Write-Host ""

$sw = [System.Diagnostics.Stopwatch]::StartNew()
python @pyArgs
$exit = $LASTEXITCODE
$sw.Stop()

Write-Host ""
Write-Host "==============================================" -ForegroundColor Cyan
if ($exit -eq 0) {
    $elapsed = "{0:N1}" -f $sw.Elapsed.TotalSeconds
    Write-Host (" Done in " + $elapsed + "s") -ForegroundColor Green
    if (Test-Path ".\out\summary.txt") {
        Write-Host ""
        Write-Host "----- out\summary.txt -----" -ForegroundColor Cyan
        Get-Content ".\out\summary.txt"
    }
} else {
    $elapsed = "{0:N1}" -f $sw.Elapsed.TotalSeconds
    Write-Host (" FAILED (exit " + $exit + ") after " + $elapsed + "s") -ForegroundColor Red
    exit $exit
}
