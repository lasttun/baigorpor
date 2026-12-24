param(
  [switch]$TestPaywall,
  [switch]$UseEmulators,
  [switch]$UseMockMode,
  [int]$Port = 8088
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$betaUnlock = if ($TestPaywall) { 'false' } else { 'true' }
$useEmu = if ($UseEmulators) { 'true' } else { 'false' }

Write-Host "Starting Baigorpor Web on http://localhost:$Port (BETA_UNLOCK=$betaUnlock, USE_EMULATORS=$useEmu)" -ForegroundColor Cyan

flutter run -d chrome `
  --web-port $Port `
  --dart-define="BETA_UNLOCK=$betaUnlock" `
  --dart-define="USE_EMULATORS=$useEmu"
