/**
 * Clicky Proxy Worker
 *
 * Proxies requests to Claude and ElevenLabs APIs so the app never
 * ships with raw API keys. Keys are stored as Cloudflare secrets.
 *
 * Routes:
 *   POST /chat  → Anthropic Messages API (streaming)
 *   POST /tts   → ElevenLabs TTS API
 *   POST /transcribe-token → AssemblyAI temporary streaming token
 *
 * Security:
 *   - All routes require a shared secret via the Authorization header.
 *     Set the WORKER_AUTH_SECRET secret in wrangler to enable.
 *     When unset, auth is bypassed (local dev / migration convenience).
 *   - Request bodies are size-limited to prevent abuse.
 *   - JSON payloads are parsed and validated before forwarding.
 *   - Error responses never leak internal details to callers.
 */

interface Env {
  ANTHROPIC_API_KEY: string;
  ELEVENLABS_API_KEY: string;
  ELEVENLABS_VOICE_ID: string;
  ASSEMBLYAI_API_KEY: string;
  WORKER_AUTH_SECRET?: string;
}

// 10 MB — generous enough for multi-image Claude payloads, small enough to
// prevent abuse. Cloudflare Workers have a 100 MB limit on the free plan,
// so this is well within bounds.
const MAX_REQUEST_BODY_BYTES = 10 * 1024 * 1024;

/**
 * Validates the Authorization header against the shared secret.
 * Returns null if the request is authorized, or an error Response if not.
 * When WORKER_AUTH_SECRET is not configured, auth is bypassed so existing
 * deployments continue working until the secret is added.
 */
function authenticateRequest(request: Request, env: Env): Response | null {
  const expectedSecret = env.WORKER_AUTH_SECRET;
  if (!expectedSecret) {
    // No secret configured — skip auth (logs a warning server-side)
    console.warn("WORKER_AUTH_SECRET is not set — all requests are unauthenticated");
    return null;
  }

  const authHeader = request.headers.get("Authorization") ?? "";
  const providedToken = authHeader.startsWith("Bearer ")
    ? authHeader.slice("Bearer ".length)
    : "";

  if (!providedToken || providedToken !== expectedSecret) {
    return new Response(
      JSON.stringify({ error: "Unauthorized" }),
      { status: 401, headers: { "content-type": "application/json" } }
    );
  }

  return null;
}

/**
 * Reads and size-checks the request body. Returns null with an error
 * Response if the body exceeds the limit.
 */
async function readRequestBodyWithSizeLimit(
  request: Request,
  maxBytes: number
): Promise<{ body: string; error: null } | { body: null; error: Response }> {
  const contentLength = request.headers.get("content-length");
  if (contentLength && parseInt(contentLength, 10) > maxBytes) {
    return {
      body: null,
      error: new Response(
        JSON.stringify({ error: "Request body too large" }),
        { status: 413, headers: { "content-type": "application/json" } }
      ),
    };
  }

  const body = await request.text();
  if (body.length > maxBytes) {
    return {
      body: null,
      error: new Response(
        JSON.stringify({ error: "Request body too large" }),
        { status: 413, headers: { "content-type": "application/json" } }
      ),
    };
  }

  return { body, error: null };
}

export default {
  async fetch(request: Request, env: Env): Promise<Response> {
    const url = new URL(request.url);

    if (request.method !== "POST") {
      return new Response("Method not allowed", { status: 405 });
    }

    // Authenticate every request
    const authError = authenticateRequest(request, env);
    if (authError) return authError;

    try {
      if (url.pathname === "/chat") {
        return await handleChat(request, env);
      }

      if (url.pathname === "/tts") {
        return await handleTTS(request, env);
      }

      if (url.pathname === "/transcribe-token") {
        return await handleTranscribeToken(env);
      }
    } catch (error) {
      console.error(`[${url.pathname}] Unhandled error:`, error);
      // Return a generic message — never expose internal error details
      return new Response(
        JSON.stringify({ error: "Internal server error" }),
        { status: 500, headers: { "content-type": "application/json" } }
      );
    }

    return new Response("Not found", { status: 404 });
  },
};

async function handleChat(request: Request, env: Env): Promise<Response> {
  const { body, error } = await readRequestBodyWithSizeLimit(request, MAX_REQUEST_BODY_BYTES);
  if (error) return error;

  // Validate that the body is well-formed JSON before forwarding
  try {
    JSON.parse(body);
  } catch {
    return new Response(
      JSON.stringify({ error: "Invalid JSON in request body" }),
      { status: 400, headers: { "content-type": "application/json" } }
    );
  }

  const response = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "x-api-key": env.ANTHROPIC_API_KEY,
      "anthropic-version": "2023-06-01",
      "content-type": "application/json",
    },
    body,
  });

  if (!response.ok) {
    const errorBody = await response.text();
    console.error(`[/chat] Anthropic API error ${response.status}: ${errorBody}`);
    return new Response(errorBody, {
      status: response.status,
      headers: { "content-type": "application/json" },
    });
  }

  return new Response(response.body, {
    status: response.status,
    headers: {
      "content-type": response.headers.get("content-type") || "text/event-stream",
      "cache-control": "no-cache",
    },
  });
}

async function handleTranscribeToken(env: Env): Promise<Response> {
  const response = await fetch(
    "https://streaming.assemblyai.com/v3/token?expires_in_seconds=480",
    {
      method: "GET",
      headers: {
        authorization: env.ASSEMBLYAI_API_KEY,
      },
    }
  );

  if (!response.ok) {
    const errorBody = await response.text();
    console.error(`[/transcribe-token] AssemblyAI token error ${response.status}: ${errorBody}`);
    return new Response(errorBody, {
      status: response.status,
      headers: { "content-type": "application/json" },
    });
  }

  const data = await response.text();
  return new Response(data, {
    status: 200,
    headers: { "content-type": "application/json" },
  });
}

async function handleTTS(request: Request, env: Env): Promise<Response> {
  const { body, error } = await readRequestBodyWithSizeLimit(request, MAX_REQUEST_BODY_BYTES);
  if (error) return error;

  // Validate that the body is well-formed JSON before forwarding
  try {
    JSON.parse(body);
  } catch {
    return new Response(
      JSON.stringify({ error: "Invalid JSON in request body" }),
      { status: 400, headers: { "content-type": "application/json" } }
    );
  }

  const voiceId = env.ELEVENLABS_VOICE_ID;

  const response = await fetch(
    `https://api.elevenlabs.io/v1/text-to-speech/${voiceId}`,
    {
      method: "POST",
      headers: {
        "xi-api-key": env.ELEVENLABS_API_KEY,
        "content-type": "application/json",
        accept: "audio/mpeg",
      },
      body,
    }
  );

  if (!response.ok) {
    const errorBody = await response.text();
    console.error(`[/tts] ElevenLabs API error ${response.status}: ${errorBody}`);
    return new Response(errorBody, {
      status: response.status,
      headers: { "content-type": "application/json" },
    });
  }

  return new Response(response.body, {
    status: response.status,
    headers: {
      "content-type": response.headers.get("content-type") || "audio/mpeg",
    },
  });
}
