# ============================================================================
# Post-Deployment Script: Complete App Registration Setup
# ============================================================================
# DISCLAIMER: This script is provided as a proof of concept (POC) only.
# It is not recommended for production or enterprise use.
# ============================================================================
# Run this AFTER deploying app-registrations.bicep.
# It handles steps that Bicep's Microsoft Graph extension can't do declaratively:
#   1. Set the Application ID URI on the server app
#   2. Create a client secret on the server app (for APIM OBO exchange)
#   3. Add Microsoft Graph User.Read to the client app (mcpvscode)
#   4. Grant admin consent for API permissions
#
# Prerequisites:
#   - Azure CLI logged in with Application Administrator or Global Administrator role
#   - The Bicep deployment must have completed successfully
#
# Usage:
#   .\infra\post-deploy.ps1 -ResourceGroup <your-rg>
# ============================================================================

param(
    [Parameter(Mandatory = $true)]
    [string]$ResourceGroup,

    [string]$ServerAppName = 'mcpapiapp',
    [string]$ConsumerAppName = 'mcpclientapp',
    [string]$ClientAppName = 'mcpvscode'
)

$ErrorActionPreference = "Stop"

# ---------------------------------------------------------------------------
# Step 0: Discover app registrations
# ---------------------------------------------------------------------------
Write-Host "`n=== Discovering app registrations ===" -ForegroundColor Cyan

$serverAppId = az ad app list --display-name $ServerAppName --query "[0].appId" -o tsv
$consumerAppId = az ad app list --display-name $ConsumerAppName --query "[0].appId" -o tsv
$clientAppId = az ad app list --display-name $ClientAppName --query "[0].appId" -o tsv
$accessMcpScopeId = az ad app list --display-name $ServerAppName --query "[0].api.oauth2PermissionScopes[?value=='access_mcp'].id | [0]" -o tsv

Write-Host "  Server app (mcpapiapp):     $serverAppId"
Write-Host "  Consumer app (mcpclientapp): $consumerAppId"
Write-Host "  Client app (mcpvscode):      $clientAppId"
Write-Host "  access_mcp scope ID:         $accessMcpScopeId"

if (-not $serverAppId -or -not $consumerAppId -or -not $clientAppId) {
    Write-Error "Could not find all 3 app registrations. Ensure the Bicep deployment completed successfully."
    exit 1
}

# ---------------------------------------------------------------------------
# Step 1: Set Application ID URI on server app
# ---------------------------------------------------------------------------
Write-Host "`n=== Step 1: Setting Application ID URI ===" -ForegroundColor Cyan

$idUri = "api://$serverAppId"
az ad app update --id $serverAppId --identifier-uris $idUri
Write-Host "  Set identifierUri to: $idUri"

# ---------------------------------------------------------------------------
# Step 2: Create client secret on server app (for APIM OBO exchange)
# ---------------------------------------------------------------------------
Write-Host "`n=== Step 2: Creating client secret for mcpapiapp ===" -ForegroundColor Cyan

$secretResult = az ad app credential reset `
    --id $serverAppId `
    --display-name "APIM-OBO-Secret" `
    --years 1 `
    --output json | ConvertFrom-Json

$clientSecret = $secretResult.password
Write-Host "  Client Secret created (save this — it won't be shown again):"
Write-Host "  $clientSecret" -ForegroundColor Yellow
Write-Host ""
Write-Host "  Store this as an APIM Named Value (e.g., 'mcpapiapp-client-secret')." -ForegroundColor Yellow

# ---------------------------------------------------------------------------
# Step 3: Add Microsoft Graph User.Read to the client app (mcpvscode)
# ---------------------------------------------------------------------------
Write-Host "`n=== Step 3: Adding Microsoft Graph User.Read to mcpvscode ===" -ForegroundColor Cyan

# Microsoft Graph App ID and User.Read (delegated) permission ID are well-known
$msGraphAppId = "00000003-0000-0000-c000-000000000000"
$userReadPermId = "e1fe6dd8-ba31-4d61-89e7-88639da4683d"

az ad app permission add --id $clientAppId --api $msGraphAppId --api-permissions "$userReadPermId=Scope"
Write-Host "  Added Microsoft Graph User.Read (Delegated) to mcpvscode"

# ---------------------------------------------------------------------------
# Step 4: Grant admin consent
# ---------------------------------------------------------------------------
Write-Host "`n=== Step 4: Granting admin consent ===" -ForegroundColor Cyan

# Grant admin consent for the server app's Graph permissions
$serverSpId = az ad sp show --id $serverAppId --query "id" -o tsv
az ad app permission admin-consent --id $serverAppId 2>$null
Write-Host "  Admin consent granted for mcpapiapp (Microsoft Graph User.Read)"

# Grant admin consent for consumer app (access_mcp — required for OBO flow)
az ad app permission admin-consent --id $consumerAppId 2>$null
Write-Host "  Admin consent granted for mcpclientapp (access_mcp)"

# Grant admin consent for client app (User.Read)
az ad app permission admin-consent --id $clientAppId 2>$null
Write-Host "  Admin consent granted for mcpvscode (Microsoft Graph User.Read)"

# ---------------------------------------------------------------------------
# Summary
# ---------------------------------------------------------------------------
Write-Host "`n=== Deployment Complete ===" -ForegroundColor Green
Write-Host ""
Write-Host "  Server App (mcpapiapp)"
Write-Host "    App ID:          $serverAppId"
Write-Host "    API URI:         api://$serverAppId"
Write-Host "    Scope:           api://$serverAppId/access_mcp"
Write-Host ""
Write-Host "  Consumer App (mcpclientapp)"
Write-Host "    App ID:          $consumerAppId"
Write-Host ""
Write-Host "  Client App (mcpvscode)"
Write-Host "    App ID:          $clientAppId"
Write-Host ""
Write-Host "  APIM Named Values to configure:" -ForegroundColor Yellow
Write-Host "    mcpapiapp-client-id:     $serverAppId"
Write-Host "    mcpapiapp-client-secret: (saved above)"
Write-Host "    tenant-id:               $(az account show --query tenantId -o tsv)"
Write-Host ""
