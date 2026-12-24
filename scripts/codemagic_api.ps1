<#
.SYNOPSIS
  Trigger and inspect Codemagic CI builds from Windows PowerShell using REST API.
  Reads credentials strictly from environment variables (never store tokens in git):
    $env:CODEMAGIC_TOKEN   - Personal API token from Codemagic > Teams > Integrations
    $env:CODEMAGIC_APP_ID  - App ID from Codemagic URL / settings

.EXAMPLES
  .\scripts\codemagic_api.ps1 -Action status
  .\scripts\codemagic_api.ps1 -Action trigger -Branch main -WorkflowId ios-release
  .\scripts\codemagic_api.ps1 -Action detail -BuildId <build_id>
#>
param(
  [ValidateSet('status', 'trigger', 'detail')]
  [string]$Action = 'status',
  [string]$Branch = 'main',
  [string]$WorkflowId = 'ios-release',
  [string]$BuildId = ''
)

$ErrorActionPreference = 'Stop'
$token = $env:CODEMAGIC_TOKEN
$appId = $env:CODEMAGIC_APP_ID

if ([string]::IsNullOrWhiteSpace($token)) {
  throw "Missing env var CODEMAGIC_TOKEN. Set it first: `$env:CODEMAGIC_TOKEN = '...'"
}

$headers = @{
  'x-auth-token' = $token
  'Content-Type' = 'application/json'
}

switch ($Action) {
  'status' {
    $uri = if ($appId) { "https://api.codemagic.io/builds?appId=$appId" } else { "https://api.codemagic.io/builds" }
    $resp = Invoke-RestMethod -Method Get -Uri $uri -Headers $headers
    $resp.builds | Select-Object -First 10 _id, status, branch, workflowId, createdAt, finishedAt | Format-Table -AutoSize
  }
  'trigger' {
    if ([string]::IsNullOrWhiteSpace($appId)) {
      throw "Missing env var CODEMAGIC_APP_ID. Set it first: `$env:CODEMAGIC_APP_ID = '...'"
    }
    $body = @{
      appId      = $appId
      workflowId = $WorkflowId
      branch     = $Branch
    } | ConvertTo-Json
    $resp = Invoke-RestMethod -Method Post -Uri "https://api.codemagic.io/builds" -Headers $headers -Body $body
    Write-Output "Triggered buildId: $($resp.buildId)"
  }
  'detail' {
    if ([string]::IsNullOrWhiteSpace($BuildId)) {
      throw "Please pass -BuildId <id>"
    }
    $resp = Invoke-RestMethod -Method Get -Uri "https://api.codemagic.io/builds/$BuildId" -Headers $headers
    $b = $resp.build
    Write-Output "Build: $($b._id) | Status: $($b.status) | Workflow: $($b.workflowId) | Branch: $($b.branch)"
    if ($b.buildActions) {
      $b.buildActions | Select-Object name, status, logUrl | Format-Table -AutoSize
    }
  }
}
