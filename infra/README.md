# App Registrations for MCP OBO Architecture

> **Disclaimer:** This code is provided as a **proof of concept (POC) only**. It is not recommended for production or enterprise use. There is no warranty or official support — use at your own risk. This project is not endorsed by or affiliated with Microsoft.

This folder contains scripts to create the 3 Entra ID (Azure AD) app registrations needed for the MCP On-Behalf-Of (OBO) flow through Azure API Management.

## What Gets Created

| App Registration | Purpose |
|---|---|
| **mcpapiapp** | Server/API app — exposes the `access_mcp` scope, holds the client secret used by APIM for OBO token exchange |
| **mcpclientapp** | Consumer app — represents APIM (or any backend) that calls the MCP API on behalf of users |
| **mcpvscode** | Client app — public client for VS Code, MCP Inspector, or any interactive tool |

## Prerequisites

- **Azure CLI** — [Install](https://learn.microsoft.com/cli/azure/install-azure-cli)
- **Bicep CLI v0.30+** — Ships with Azure CLI. Verify: `az bicep version`
- **Entra ID permissions** — You need **Application Administrator** (or Global Administrator) role
- **A resource group** — The Bicep deployment targets a resource group (it only creates Entra ID objects, not Azure resources, but a resource group is required as a deployment scope)

## Quick Start

```powershell
# 1. Log in to Azure
az login

# 2. Run the deployment (creates apps + configures them)
.\infra\deploy.ps1 -ResourceGroup <your-rg>
```

That's it. The script will:
1. Deploy the Bicep template (creates 3 app registrations + service principals)
2. Set the Application ID URI (`api://<appId>`) on the server app
3. Create a client secret on the server app (printed once — save it!)
4. Add Microsoft Graph `User.Read` to the client app
5. Grant admin consent for all required permissions

## Custom App Names

You can override the default app names:

```powershell
.\infra\deploy.ps1 -ResourceGroup myRG `
    -ServerAppName "my-mcp-api" `
    -ConsumerAppName "my-mcp-consumer" `
    -ClientAppName "my-mcp-client"
```

## Files

| File | Description |
|---|---|
| `app-registrations.bicep` | Bicep template — creates the 3 app registrations and service principals |
| `bicepconfig.json` | Enables the Microsoft Graph Bicep extension (required) |
| `post-deploy.ps1` | Post-deployment script — handles steps Bicep can't do declaratively (see below) |
| `deploy.ps1` | Wrapper script — runs Bicep deploy then post-deploy in one command |

## Why a Post-Deployment Script?

Bicep's Microsoft Graph extension can create app registrations, but several configuration steps aren't supported declaratively. `post-deploy.ps1` fills those gaps:

1. **Sets the Application ID URI** (`api://<appId>`) on the server app — Bicep can't set `identifierUris`
2. **Creates a client secret** on the server app — APIM needs this to perform the OBO token exchange
3. **Adds Microsoft Graph `User.Read`** (Delegated) to the client app (mcpvscode) — configures the Graph permission on the VS Code app
4. **Grants admin consent** for all required permissions — server app (Graph User.Read), consumer app (access_mcp), and client app (User.Read)

Without this script, the apps would be created but not fully functional.

### Running Post-Deploy Separately

Normally `deploy.ps1` runs everything for you. But if you need to re-run just the post-deployment steps (e.g., the Bicep part succeeded but post-deploy failed):

```powershell
.\infra\post-deploy.ps1 -ResourceGroup <your-rg>
```

With custom app names:

```powershell
.\infra\post-deploy.ps1 -ResourceGroup <your-rg> `
    -ServerAppName "my-mcp-api" `
    -ConsumerAppName "my-mcp-consumer" `
    -ClientAppName "my-mcp-client"
```

## After Deployment

You'll need to configure these values in your APIM instance (as Named Values or in policies):

- **`mcpapiapp-client-id`** — Server app's Application (client) ID (printed in output)
- **`mcpapiapp-client-secret`** — The secret printed during deployment
- **`tenant-id`** — Your Entra ID tenant ID

The full scope string for token requests is: `api://<serverAppId>/access_mcp`

## Architecture Reference

```
VS Code (mcpvscode)
  │
  │  access token (scope: access_mcp)
  ▼
APIM (mcpclientapp)
  │
  │  OBO exchange → new token (scope: User.Read)
  ▼
Azure Function (mcpapiapp)
  │
  │  calls Microsoft Graph
  ▼
Microsoft Graph API
```
