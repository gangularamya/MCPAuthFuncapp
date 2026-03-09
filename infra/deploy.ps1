# ============================================================================
# Deploy App Registrations for MCP OBO Architecture
# ============================================================================
# DISCLAIMER: This script is provided as a proof of concept (POC) only.
# It is not recommended for production or enterprise use.
# ============================================================================
# This script deploys the Bicep template and runs post-deployment steps.
#
# Usage:
#   .\infra\deploy.ps1 -ResourceGroup <your-rg>
#
# What it does:
#   1. Deploys app-registrations.bicep (creates 3 app registrations)
#   2. Runs post-deploy.ps1 (sets identifierUri, creates secret, grants consent)
# ============================================================================

param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [string]$ServerAppName = 'mcpapiapp',
    [string]$ConsumerAppName = 'mcpclientapp',
    [string]$ClientAppName = 'mcpvscode'
)

$ErrorActionPreference = "Stop"
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host "=== Deploying App Registrations ===" -ForegroundColor Cyan
Write-Host "  Resource Group: $ResourceGroup"
Write-Host ""

# Step 1: Deploy Bicep
Write-Host "--- Step 1: Deploying Bicep template ---" -ForegroundColor Cyan
az deployment group create `
    --resource-group $ResourceGroup `
    --template-file "$scriptDir\app-registrations.bicep" `
    --name "mcp-app-registrations-$(Get-Date -Format 'yyyyMMdd-HHmmss')" `
    --parameters serverAppName=$ServerAppName consumerAppName=$ConsumerAppName clientAppName=$ClientAppName

if ($LASTEXITCODE -ne 0) {
    Write-Error "Bicep deployment failed."
    exit 1
}

Write-Host "  Bicep deployment succeeded." -ForegroundColor Green
Write-Host ""

# Step 2: Post-deployment
Write-Host "--- Step 2: Running post-deployment steps ---" -ForegroundColor Cyan
& "$scriptDir\post-deploy.ps1" -ResourceGroup $ResourceGroup -ServerAppName $ServerAppName -ConsumerAppName $ConsumerAppName -ClientAppName $ClientAppName
