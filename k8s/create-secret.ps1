<#
.SYNOPSIS
  Safely creates or updates the Kubernetes Secret 'campustrack-secret'
  using JWT_SECRET and JWT_EXPIRES_IN from server/.env without displaying secret values.
#>

$ErrorActionPreference = "Stop"

$envFile = Join-Path $PSScriptRoot "..\server\.env"
if (-not (Test-Path $envFile)) {
  Write-Error "Environment file not found: $envFile"
  exit 1
}

$jwtSecret = $null
$jwtExpiresIn = "8h"

foreach ($line in Get-Content $envFile) {
  $trimmed = $line.Trim()
  if ($trimmed -eq "" -or $trimmed.StartsWith("#")) { continue }
  if ($trimmed -match "^JWT_SECRET=(.+)$") {
    $jwtSecret = $Matches[1].Trim().Trim('"').Trim("'")
  }
  elseif ($trimmed -match "^JWT_EXPIRES_IN=(.+)$") {
    $jwtExpiresIn = $Matches[1].Trim().Trim('"').Trim("'")
  }
}

if ([string]::IsNullOrWhiteSpace($jwtSecret)) {
  Write-Error "JWT_SECRET not found or empty in server/.env"
  exit 1
}

# Generate secret YAML in-memory and pipe directly to kubectl apply without logging values
$secretYaml = kubectl create secret generic campustrack-secret `
  --from-literal="JWT_SECRET=$jwtSecret" `
  --from-literal="JWT_EXPIRES_IN=$jwtExpiresIn" `
  --dry-run=client -o yaml

$secretYaml | kubectl apply -f - | Out-Null

# Clear sensitive variable from memory
$jwtSecret = $null
$secretYaml = $null

Write-Output "Kubernetes secret 'campustrack-secret' applied safely from server/.env (values hidden)."
