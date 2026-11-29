import express from "express";
import { timingSafeEqual } from "node:crypto";
import { GoogleGenAI } from "@google/genai";
import { McpServer } from "@modelcontextprotocol/sdk/server/mcp.js";
import { StreamableHTTPServerTransport } from "@modelcontextprotocol/sdk/server/streamableHttp.js";
import { z } from "zod";

const app = express();
app.use(express.json({ limit: "1mb" }));

const port = Number(process.env.PORT || 3000);
const geminiApiKey = process.env.GEMINI_API_KEY;
const bridgeAccessToken = process.env.BRIDGE_ACCESS_TOKEN;
const modelName = process.env.GEMINI_MODEL || "gemini-2.5-flash";

if (!geminiApiKey) {
  throw new Error("Missing required environment variable: GEMINI_API_KEY");
}
if (!bridgeAccessToken) {
  throw new Error("Missing required environment variable: BRIDGE_ACCESS_TOKEN");
}

const genAI = new GoogleGenAI({ apiKey: geminiApiKey });

function hasValidBearerToken(req) {
  const header = req.get("authorization") || "";
  const supplied = header.startsWith("Bearer ") ? header.slice(7) : "";
  const expectedBuffer = Buffer.from(bridgeAccessToken);
  const suppliedBuffer = Buffer.from(supplied);

  return suppliedBuffer.length === expectedBuffer.length
    && timingSafeEqual(suppliedBuffer, expectedBuffer);
}

app.get("/health", (_req, res) => {
  res.json({ ok: true, service: "bo1-gemini-bridge" });
});

app.all("/mcp", async (req, res) => {
  if (!hasValidBearerToken(req)) {
    res.set("WWW-Authenticate", "Bearer");
    return res.status(401).json({ error: "Unauthorized" });
  }

  const server = new McpServer({
    name: "bo1-gemini-bridge",
    version: "0.1.0"
  });

  server.tool(
    "ask_gemini",
    "Send a text prompt to Google Gemini and return its response. Do not include passwords, API keys, or other secrets in the prompt.",
    {
      prompt: z.string().min(1).max(20000)
    },
    async ({ prompt }) => {
      try {
        const result = await genAI.models.generateContent({
          model: modelName,
          contents: prompt
        });
        const answer = result.text || "Gemini returned no text.";
        return { content: [{ type: "text", text: answer }] };
      } catch (error) {
        console.error("Gemini request failed:", error?.message || "Unknown error");
        return {
          isError: true,
          content: [{ type: "text", text: "Gemini request failed. Check the bridge logs and API configuration." }]
        };
      }
    }
  );

  const transport = new StreamableHTTPServerTransport({
    sessionIdGenerator: undefined,
    enableJsonResponse: true
  });

  res.on("close", () => {
    void transport.close();
    void server.close();
  });

  try {
    await server.connect(transport);
    await transport.handleRequest(req, res, req.body);
  } catch (error) {
    console.error("MCP request failed:", error?.message || "Unknown error");
    if (!res.headersSent) {
      res.status(500).json({ error: "MCP request failed" });
    }
  }
});

app.listen(port, "0.0.0.0", () => {
  console.log(`Gemini MCP bridge listening on port ${port}`);
});
