import {
  env,
  createExecutionContext,
  waitOnExecutionContext,
} from "cloudflare:test";
import { describe, it, expect, vi, beforeEach } from "vitest";
import worker from "./index";

// The env populated by vitest-pool-workers doesn't include secrets,
// so we cast env to `any` and merge in test-only values.
const testEnv = {
  ...(env as any),
  ANTHROPIC_API_KEY: "test-anthropic-key",
  ELEVENLABS_API_KEY: "test-elevenlabs-key",
  ELEVENLABS_VOICE_ID: "test-voice-id",
  ASSEMBLYAI_API_KEY: "test-assemblyai-key",
};

// --- helpers ---

async function callWorker(
  method: string,
  path: string,
  body?: string
): Promise<Response> {
  const url = `https://test.example.com${path}`;
  const request = new Request(url, {
    method,
    body: method === "POST" ? (body ?? "{}") : undefined,
    headers:
      method === "POST"
        ? { "content-type": "application/json" }
        : undefined,
  });
  const ctx = createExecutionContext();
  const response = await worker.fetch(request, testEnv, ctx);
  await waitOnExecutionContext(ctx);
  return response;
}

// --- tests ---

describe("Worker routing", () => {
  it("returns 405 for GET requests", async () => {
    const response = await callWorker("GET", "/chat");
    expect(response.status).toBe(405);
    expect(await response.text()).toBe("Method not allowed");
  });

  it("returns 405 for PUT requests", async () => {
    const response = await callWorker("PUT", "/chat");
    expect(response.status).toBe(405);
  });

  it("returns 404 for unknown POST paths", async () => {
    const response = await callWorker("POST", "/unknown");
    expect(response.status).toBe(404);
    expect(await response.text()).toBe("Not found");
  });

  it("returns 404 for POST to root path", async () => {
    const response = await callWorker("POST", "/");
    expect(response.status).toBe(404);
  });
});

describe("POST /chat", () => {
  beforeEach(() => {
    vi.restoreAllMocks();
  });

  it("proxies request body to Anthropic API", async () => {
    const mockResponseBody = JSON.stringify({
      content: [{ type: "text", text: "Hello" }],
    });

    const fetchSpy = vi
      .spyOn(globalThis, "fetch")
      .mockResolvedValueOnce(
        new Response(mockResponseBody, {
          status: 200,
          headers: { "content-type": "application/json" },
        })
      );

    const requestBody = JSON.stringify({
      model: "claude-sonnet-4-6",
      messages: [{ role: "user", content: "Hi" }],
    });

    const response = await callWorker("POST", "/chat", requestBody);
    expect(response.status).toBe(200);

    // Verify the Anthropic API was called with correct headers
    expect(fetchSpy).toHaveBeenCalledOnce();
    const [calledUrl, calledInit] = fetchSpy.mock.calls[0];
    expect(calledUrl).toBe("https://api.anthropic.com/v1/messages");
    expect((calledInit as RequestInit).headers).toEqual(
      expect.objectContaining({
        "x-api-key": "test-anthropic-key",
        "anthropic-version": "2023-06-01",
        "content-type": "application/json",
      })
    );
  });

  it("forwards Anthropic error responses", async () => {
    vi.spyOn(globalThis, "fetch").mockResolvedValueOnce(
      new Response('{"error":"invalid_api_key"}', {
        status: 401,
        headers: { "content-type": "application/json" },
      })
    );

    const response = await callWorker("POST", "/chat", "{}");
    expect(response.status).toBe(401);
    const body = await response.text();
    expect(body).toContain("invalid_api_key");
  });
});

describe("POST /tts", () => {
  beforeEach(() => {
    vi.restoreAllMocks();
  });

  it("proxies request to ElevenLabs with correct voice ID", async () => {
    const fetchSpy = vi
      .spyOn(globalThis, "fetch")
      .mockResolvedValueOnce(
        new Response(new Uint8Array([0xff, 0xd8]), {
          status: 200,
          headers: { "content-type": "audio/mpeg" },
        })
      );

    const requestBody = JSON.stringify({
      text: "Hello world",
      model_id: "eleven_flash_v2_5",
    });

    const response = await callWorker("POST", "/tts", requestBody);
    expect(response.status).toBe(200);

    const [calledUrl, calledInit] = fetchSpy.mock.calls[0];
    expect(calledUrl).toBe(
      "https://api.elevenlabs.io/v1/text-to-speech/test-voice-id"
    );
    expect((calledInit as RequestInit).headers).toEqual(
      expect.objectContaining({
        "xi-api-key": "test-elevenlabs-key",
        "content-type": "application/json",
        accept: "audio/mpeg",
      })
    );
  });

  it("forwards ElevenLabs error responses", async () => {
    vi.spyOn(globalThis, "fetch").mockResolvedValueOnce(
      new Response('{"detail":"Unauthorized"}', {
        status: 401,
        headers: { "content-type": "application/json" },
      })
    );

    const response = await callWorker("POST", "/tts", "{}");
    expect(response.status).toBe(401);
    const body = await response.text();
    expect(body).toContain("Unauthorized");
  });
});

describe("POST /transcribe-token", () => {
  beforeEach(() => {
    vi.restoreAllMocks();
  });

  it("fetches a token from AssemblyAI", async () => {
    const tokenResponse = JSON.stringify({ token: "temp-token-abc" });
    const fetchSpy = vi
      .spyOn(globalThis, "fetch")
      .mockResolvedValueOnce(
        new Response(tokenResponse, {
          status: 200,
          headers: { "content-type": "application/json" },
        })
      );

    const response = await callWorker("POST", "/transcribe-token");
    expect(response.status).toBe(200);

    const body = await response.json();
    expect(body).toEqual({ token: "temp-token-abc" });

    // Verify the AssemblyAI token endpoint was called with the API key
    const [calledUrl, calledInit] = fetchSpy.mock.calls[0];
    expect(calledUrl).toBe(
      "https://streaming.assemblyai.com/v3/token?expires_in_seconds=480"
    );
    expect((calledInit as RequestInit).headers).toEqual(
      expect.objectContaining({
        authorization: "test-assemblyai-key",
      })
    );
  });

  it("forwards AssemblyAI error responses", async () => {
    vi.spyOn(globalThis, "fetch").mockResolvedValueOnce(
      new Response('{"error":"Forbidden"}', {
        status: 403,
        headers: { "content-type": "application/json" },
      })
    );

    const response = await callWorker("POST", "/transcribe-token");
    expect(response.status).toBe(403);
    const body = await response.text();
    expect(body).toContain("Forbidden");
  });
});

describe("Error handling", () => {
  beforeEach(() => {
    vi.restoreAllMocks();
  });

  it("returns 500 when upstream fetch throws", async () => {
    vi.spyOn(globalThis, "fetch").mockRejectedValueOnce(
      new Error("Network error")
    );

    const response = await callWorker("POST", "/chat", "{}");
    expect(response.status).toBe(500);
    const body = await response.json();
    expect(body.error).toContain("Network error");
  });
});
