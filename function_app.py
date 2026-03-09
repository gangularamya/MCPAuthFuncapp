# =============================================================================
# DISCLAIMER: This code is provided as a proof of concept (POC) only.
# It is not recommended for production or enterprise use.
# =============================================================================

import azure.functions as func
import logging
import json
import requests

app = func.FunctionApp(http_auth_level=func.AuthLevel.ANONYMOUS)


def get_user_context(req: func.HttpRequest) -> dict:
    """Extract user context from forwarded headers (set by APIM policy)."""
    return {
        "user_id": req.headers.get("X-User-Id", "anonymous"),
        "user_email": req.headers.get("X-User-Email", ""),
        "has_token": "Authorization" in req.headers
    }

@app.route(route="hello")
def hello(req: func.HttpRequest) -> func.HttpResponse:
    """Simple HTTP trigger function that returns a greeting."""
    logging.info('Python HTTP trigger function processed a request.')

    name = req.params.get('name')
    if not name:
        try:
            req_body = req.get_json()
        except ValueError:
            pass
        else:
            name = req_body.get('name')

    if name:
        return func.HttpResponse(
            json.dumps({"message": f"Hello, {name}!"}),
            mimetype="application/json",
            status_code=200
        )
    else:
        return func.HttpResponse(
            json.dumps({"message": "Hello! Pass a name in the query string or request body for a personalized greeting."}),
            mimetype="application/json",
            status_code=200
        )


@app.route(route="echo", methods=["POST"])
def echo(req: func.HttpRequest) -> func.HttpResponse:
    """Echo function that returns the request body - useful for testing."""
    logging.info('Echo function processed a request.')
    
    try:
        req_body = req.get_json()
        return func.HttpResponse(
            json.dumps({"echo": req_body}),
            mimetype="application/json",
            status_code=200
        )
    except ValueError:
        return func.HttpResponse(
            json.dumps({"error": "Invalid JSON in request body"}),
            mimetype="application/json",
            status_code=400
        )


@app.route(route="tools", methods=["GET"])
def get_tools(req: func.HttpRequest) -> func.HttpResponse:
    """Returns a list of available tools - useful for MCP testing."""
    logging.info('Get tools function processed a request.')
    
    tools = [
        {
            "name": "get_weather",
            "description": "Get current weather for a location",
            "parameters": {
                "type": "object",
                "properties": {
                    "location": {"type": "string", "description": "City name"}
                },
                "required": ["location"]
            }
        },
        {
            "name": "get_time",
            "description": "Get current time for a timezone",
            "parameters": {
                "type": "object",
                "properties": {
                    "timezone": {"type": "string", "description": "Timezone (e.g., UTC, EST)"}
                },
                "required": ["timezone"]
            }
        }
    ]
    
    return func.HttpResponse(
        json.dumps({"tools": tools}),
        mimetype="application/json",
        status_code=200
    )


@app.route(route="me", methods=["GET"])
def get_me(req: func.HttpRequest) -> func.HttpResponse:
    """Get the authenticated user's profile from Microsoft Graph API."""
    logging.info('Get /me function processed a request.')
    
    # Extract the Bearer token from the Authorization header
    auth_header = req.headers.get('Authorization', '')
    logging.info(f"Authorization header received: {auth_header}...")  # Log first 30 chars for debugging
    if not auth_header.startswith('Bearer '):
        return func.HttpResponse(
            json.dumps({"error": f"Missing or invalid Authorization header. Expected 'Bearer <token>'. Received: {auth_header}..."}),
            mimetype="application/json",
            status_code=401
        )
    
    access_token = auth_header[7:]  # Remove 'Bearer ' prefix
    
    try:
        # Call Microsoft Graph API /me endpoint
        graph_url = "https://graph.microsoft.com/v1.0/me"
        headers = {
            "Authorization": f"Bearer {access_token}",
            "Content-Type": "application/json"
        }
        
        response = requests.get(graph_url, headers=headers, timeout=10)
        
        if response.status_code == 200:
            user_data = response.json()
            return func.HttpResponse(
                json.dumps(user_data),
                mimetype="application/json",
                status_code=200
            )
        else:
            logging.error(f"Graph API error: {response.status_code} - {response.text}")
            return func.HttpResponse(
                json.dumps({
                    "error": "Failed to retrieve user information from Microsoft Graph",
                    "status": response.status_code,
                    "details": response.text
                }),
                mimetype="application/json",
                status_code=response.status_code
            )
    
    except requests.exceptions.Timeout:
        logging.error("Graph API request timed out")
        return func.HttpResponse(
            json.dumps({"error": "Request to Microsoft Graph API timed out"}),
            mimetype="application/json",
            status_code=504
        )
    except requests.exceptions.RequestException as e:
        logging.error(f"Graph API request failed: {str(e)}")
        return func.HttpResponse(
            json.dumps({"error": f"Failed to call Microsoft Graph API: {str(e)}"}),
            mimetype="application/json",
            status_code=500
        )
    except Exception as e:
        logging.error(f"Unexpected error: {str(e)}")
        return func.HttpResponse(
            json.dumps({"error": f"An unexpected error occurred: {str(e)}"}),
            mimetype="application/json",
            status_code=500
        )


@app.route(route="status", methods=["GET"])
def get_status(req: func.HttpRequest) -> func.HttpResponse:
    """Simple health check endpoint with user info."""
    logging.info('Status check processed.')
    
    user = get_user_context(req)
    
    return func.HttpResponse(
        json.dumps({
            "status": "ok",
            "service": "mcp-backend",
            "authenticated": user["has_token"],
            "user": user["user_email"] or user["user_id"]
        }),
        mimetype="application/json",
        status_code=200
    )
    
