# Gemini MCP bridge

This folder contains a small, separate Node.js service that exposes one MCP tool, `ask_gemini`, for sending text prompts to Google Gemini.

It does not change the Swift/Metal engine. It is not deployed by committing these files, and a GitHub Actions secret is not automatically available to a separately hosted service.

## Required environment variables

Set these in the hosting provider's secret/environment-variable settings:

- `GEMINI_API_KEY`: API key from Google AI Studio.
- `BRIDGE_ACCESS_TOKEN`: a separate, long random bearer token used to protect the MCP endpoint.
- `PORT`: optional; defaults to `3000`.
- `GEMINI_MODEL`: optional; defaults to `gemini-2.5-flash`.

Never put either secret in source code, a commit, an issue, or a screenshot.

## Run locally

Requires Node.js 20 or newer.

```sh
cd gemini-bridge
npm install
GEMINI_API_KEY="your-key" BRIDGE_ACCESS_TOKEN="your-separate-token" npm start
```

The health check is `GET /health`. The MCP endpoint is `/mcp` and requires an `Authorization: Bearer <BRIDGE_ACCESS_TOKEN>` header.

## Current scope and limitations

- The first version supports text prompts only.
- It does not automatically read BO1 project files or images.
- It does not send messages to a Gemini consumer chat account; it calls the Gemini API.
- To use it from ChatGPT, deploy this service to a host that supports a persistent Node.js web service, then connect its HTTPS MCP endpoint and bearer token through a supported custom MCP/plugin setup.
- Do not use GitHub Actions as the web server; Actions jobs are temporary runners, not an always-on service.
- API usage is subject to Google's model availability, quotas, and billing terms.

## Security

The bridge requires a separate `BRIDGE_ACCESS_TOKEN` so an exposed endpoint cannot be freely used by strangers to spend the Gemini API quota. Rotate the token if it is exposed. Keep the Gemini API key only in the hosting provider's secret manager.
