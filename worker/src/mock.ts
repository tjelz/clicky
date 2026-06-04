/**
 * Mock API responses when MOCK_RESPONSES=true in .dev.vars (local wrangler dev).
 */

export function isMockResponsesEnabled(env: { MOCK_RESPONSES?: string }): boolean {
  const value = env.MOCK_RESPONSES?.trim().toLowerCase();
  return value === "true" || value === "1" || value === "yes";
}

/** Minimal valid MPEG frame so AVAudioPlayer accepts the payload. */
const SILENT_MP3_BYTES = new Uint8Array([
  0xff, 0xfb, 0x90, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
  0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00,
]);

export function mockTranscribeTokenResponse(): Response {
  return new Response(
    JSON.stringify({ token: "mock-assemblyai-token-for-local-dev" }),
    { status: 200, headers: { "content-type": "application/json" } }
  );
}

export function mockTTSResponse(): Response {
  return new Response(SILENT_MP3_BYTES, {
    status: 200,
    headers: { "content-type": "audio/mpeg" },
  });
}

export async function mockChatStreamingResponse(request: Request): Promise<Response> {
  const bodyText = await request.text();
  let userPrompt = "your screen";
  const systemHasAdventure = bodyText.toLowerCase().includes("adventure mode");

  try {
    const body = JSON.parse(bodyText) as {
      system?: string;
      messages?: Array<{ role: string; content: unknown }>;
    };
    const lastUser = [...(body.messages ?? [])].reverse().find((m) => m.role === "user");
    if (lastUser && typeof lastUser.content === "string") {
      userPrompt = lastUser.content;
    } else if (Array.isArray(lastUser?.content)) {
      const textBlock = (lastUser.content as Array<{ type?: string; text?: string }>).find(
        (b) => b.type === "text" && b.text
      );
      if (textBlock?.text) {
        userPrompt = textBlock.text;
      }
    }
  } catch {
    // use default userPrompt
  }
  const includeMission =
    systemHasAdventure &&
    /help|story|storystitch|prompt|submit|step|walk|create/i.test(userPrompt);

  const missionBlock = includeMission
    ? `[MISSION]
title: Create Story in StoryStitch
objective: Create your first story on StoryStitch
intro: We'll walk through StoryStitch together — one step at a time.
steps: Go to storystitch.ai | Enter a prompt on the website | Press submit | You're done
[/MISSION]
`
    : "";

  const spokenText = includeMission
    ? ""
    : `mock worker response — you said: ${userPrompt.slice(0, 120)}`;

  const fullText = includeMission
    ? `${missionBlock}[POINT:none]`
    : `${spokenText} [POINT:none]`;

  const stream = new ReadableStream({
    start(controller) {
      const encoder = new TextEncoder();
      const payload = {
        type: "content_block_delta",
        delta: { type: "text_delta", text: fullText },
      };
      controller.enqueue(encoder.encode(`data: ${JSON.stringify(payload)}\n\n`));
      controller.enqueue(encoder.encode("data: [DONE]\n\n"));
      controller.close();
    },
  });

  return new Response(stream, {
    status: 200,
    headers: {
      "content-type": "text/event-stream",
      "cache-control": "no-cache",
    },
  });
}
