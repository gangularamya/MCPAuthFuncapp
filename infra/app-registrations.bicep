// ============================================================================
// Bicep Template: App Registrations for MCP OBO Architecture
// ============================================================================
// DISCLAIMER: This template is provided as a proof of concept (POC) only.
// It is not recommended for production or enterprise use.
// ============================================================================
// Creates 3 Entra ID (Azure AD) app registrations:
//   1. mcpapiapp   — Server/API (exposes access_mcp scope, has Graph permissions)
//   2. mcpclientapp — Consumer (backend services calling MCP API)
//   3. mcpvscode    — Client (VS Code, MCP Inspector, interactive clients)
//
// Prerequisites:
//   - Azure CLI with Bicep v0.30+ (for Microsoft Graph extension)
//   - Permissions: Application.ReadWrite.All or Application Administrator role
//
// Deploy:
//   az deployment group create \
//     --resource-group <your-rg> \
//     --template-file infra/app-registrations.bicep
// ============================================================================

extension microsoftGraphV1

// ---------------------------------------------------------------------------
// Parameters
// ---------------------------------------------------------------------------

@description('Display name for the server/API app registration')
param serverAppName string = 'mcpapiapp'

@description('Display name for the consumer app registration')
param consumerAppName string = 'mcpclientapp'

@description('Display name for the client app registration (VS Code / MCP Inspector)')
param clientAppName string = 'mcpvscode'

@description('Permission ID for the access_mcp scope. Use a stable GUID so re-deployments are idempotent. Generate one with: [guid]::NewGuid() in PowerShell.')
param accessMcpScopeId string = '7b7b3f96-2187-44a8-b8ed-7c11dbaaf7de'

@description('Redirect URI for the client app (VS Code OAuth callback)')
param clientRedirectUri string = 'http://localhost'

// ---------------------------------------------------------------------------
// 1. Server App — mcpapiapp
// ---------------------------------------------------------------------------
// This is the resource/API app. It:
//   - Exposes the access_mcp scope that clients request tokens for
//   - Needs a client secret (created post-deployment) for APIM's OBO exchange
//   - Microsoft Graph permissions (User.Read etc.) are added manually in the Portal

resource serverApp 'Microsoft.Graph/applications@v1.0' = {
  uniqueName: serverAppName
  displayName: serverAppName
  signInAudience: 'AzureADMyOrg'

  // Expose the access_mcp scope
  api: {
    oauth2PermissionScopes: [
      {
        id: accessMcpScopeId
        value: 'access_mcp'
        type: 'User'
        isEnabled: true
        adminConsentDisplayName: 'Access MCP Tools'
        adminConsentDescription: 'Allow the application to access MCP tools on behalf of the signed-in user'
        userConsentDisplayName: 'Access MCP Tools'
        userConsentDescription: 'Allow the application to access MCP tools on your behalf'
      }
    ]
  }
}

// Service principal for the server app (required for token issuance)
resource serverSp 'Microsoft.Graph/servicePrincipals@v1.0' = {
  appId: serverApp.appId
}

// ---------------------------------------------------------------------------
// 2. Consumer App — mcpclientapp
// ---------------------------------------------------------------------------
// Represents backend services/consumers that call the MCP API.
// Only needs permission to request mcpapiapp's access_mcp scope.

resource consumerApp 'Microsoft.Graph/applications@v1.0' = {
  uniqueName: consumerAppName
  displayName: consumerAppName
  signInAudience: 'AzureADMyOrg'

  // Request access to mcpapiapp's access_mcp scope
  requiredResourceAccess: [
    {
      resourceAppId: serverApp.appId
      resourceAccess: [
        {
          id: accessMcpScopeId
          type: 'Scope'
        }
      ]
    }
  ]
}

// Service principal for the consumer app
resource consumerSp 'Microsoft.Graph/servicePrincipals@v1.0' = {
  appId: consumerApp.appId
}

// ---------------------------------------------------------------------------
// 3. Client App — mcpvscode
// ---------------------------------------------------------------------------
// Generalized client for interactive use (VS Code, MCP Inspector, etc.)
// Uses public client flow (no secret) with redirect URI for OAuth.

resource clientApp 'Microsoft.Graph/applications@v1.0' = {
  uniqueName: clientAppName
  displayName: clientAppName
  signInAudience: 'AzureADMyOrg'

  // Public client (native/mobile/desktop) — no client secret needed
  publicClient: {
    redirectUris: [
      clientRedirectUri
    ]
  }
}

// Service principal for the client app
resource clientSp 'Microsoft.Graph/servicePrincipals@v1.0' = {
  appId: clientApp.appId
}

// ---------------------------------------------------------------------------
// Outputs
// ---------------------------------------------------------------------------

@description('Server app (mcpapiapp) Application (client) ID')
output serverAppClientId string = serverApp.appId

@description('Server app API URI — set this as identifierUri post-deployment')
output serverAppIdUri string = 'api://${serverApp.appId}'

@description('Consumer app (mcpclientapp) Application (client) ID')
output consumerAppClientId string = consumerApp.appId

@description('Client app (mcpvscode) Application (client) ID')
output clientAppClientId string = clientApp.appId

@description('access_mcp scope ID')
output accessMcpScopeId string = accessMcpScopeId

@description('Full scope string for token requests')
output accessMcpScope string = 'api://${serverApp.appId}/access_mcp'
