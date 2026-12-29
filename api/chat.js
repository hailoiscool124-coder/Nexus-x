import { createHash, timingSafeEqual } from "node:crypto";
import { readFileSync } from "node:fs";
import OpenAI from "openai";
import { generateSystemPrompt } from "@openuidev/lang-core";

export const maxDuration = 60;

const spec = JSON.parse(readFileSync(new URL("../openui-spec.json", import.meta.url), "utf8"));
const systemPrompt = generateSystemPrompt({
  library: spec,
  promptOptions: {
    preamble: "You help the user write and understand Lua scripts for Roblox Studio. Do not help with exploits, cheats, or bypassing Roblox protections.",
    examples: [
      `root = Answer([intro, code, more])
intro = TextBlock("This prints a greeting.")
code = CodeBlock("print('Hello')", "Greeting")
more = Button("Explain print")`,
    ],
    additionalRules: ["Put all Lua code in CodeBlock. Reply only with OpenUI Lang."],
  },
});

const digest = (s) => createHash("sha256").update(s).digest();
const fail = (status, error) => Response.json({ error }, { status });

export async function POST(request) {
  const { APP_PASSWORD, THESYS_API_KEY, OPENUI_MODEL } = process.env;
  if (!APP_PASSWORD || !THESYS_API_KEY) return fail(500, "Server is not configured");
  if (!timingSafeEqual(digest(request.headers.get("x-app-password") ?? ""), digest(APP_PASSWORD))) {
    return fail(401, "Wrong app password");
  }
  const raw = await request.text();
  if (raw.length > 200_000) return fail(413, "Too large");
  let body;
  try { body = JSON.parse(raw); } catch { return fail(400, "Invalid JSON"); }
  const { messages, script } = body ?? {};
  const valid = Array.isArray(messages) && messages.length > 0 && messages.length <= 20 &&
    messages.every((m) => ["user", "assistant"].includes(m?.role) && typeof m.content === "string") &&
    messages.at(-1).role === "user" && typeof script === "string";
  if (!valid) return fail(400, "Bad request");

  const chat = messages.map(({ role, content }) => ({ role, content }));
  chat.at(-1).content += `\n\nMy current script:\n${script}`;

  const gateway = new OpenAI({ apiKey: THESYS_API_KEY, baseURL: "https://api.thesys.dev/v1" });
  const encoder = new TextEncoder();
  const stream = new ReadableStream({
    async start(controller) {
      const send = (data) => controller.enqueue(encoder.encode(`data: ${JSON.stringify(data)}\n\n`));
      try {
        const completion = await gateway.chat.completions.create(
          {
            model: OPENUI_MODEL || "google/gemini-4-hydrogen-free",
            stream: true,
            messages: [{ role: "system", content: systemPrompt }, ...chat],
          },
          { signal: request.signal },
        );
        for await (const chunk of completion) {
          if (chunk.error) throw new Error(chunk.error.message);
          const delta = chunk.choices?.[0]?.delta?.content;
          if (delta) send({ delta });
        }
        send({ done: true });
      } catch (error) {
        send({ error: error.message });
      }
      controller.close();
    },
  });
  return new Response(stream, { headers: { "Content-Type": "text/event-stream", "Cache-Control": "no-cache" } });
}
