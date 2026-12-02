// AI notification-template suggester. Given a sample webhook payload, asks Claude
// to propose Mustache title/body templates (+ optional JSONPath filter) matching the
// shape the templating engine consumes. Optional: only runs if the self-hoster sets
// ANTHROPIC_API_KEY in the service's own environment.

const SYSTEM_PROMPT = `You write macOS notification templates for "hookgeek". Given a sample webhook payload, produce a concise notification.

Output ONLY a JSON object, no prose, no code fences:
{"title": "<mustache>", "body": "<mustache>", "filter": <jsonpath-string-or-null>}

Templates use Mustache with dot-paths into this context object:
- body.*    — the parsed JSON body (e.g. {{body.repository.full_name}})
- headers.* — request headers (allowlisted)
- query.*   — query-string params
- method    — HTTP method
- raw_body  — raw request body string
- listener_name — the listener's name

Rules:
- title: a few words naming what happened (you may include {{listener_name}}).
- body: one line with the key detail(s) from the payload.
- Only reference fields that actually exist in the sample.
- filter: usually null. Set a JSONPath (e.g. "$.body.action") ONLY if the payload clearly has a discriminator field worth filtering on.`;

export interface TemplateSuggestion {
  title: string;
  body: string;
  filter: string | null;
}

export function aiConfigured(): boolean {
  return !!process.env.ANTHROPIC_API_KEY;
}

export async function suggestTemplate(sample: unknown): Promise<TemplateSuggestion> {
  const key = process.env.ANTHROPIC_API_KEY;
  if (!key) throw new Error("ANTHROPIC_API_KEY not set");

  const res = await fetch("https://api.anthropic.com/v1/messages", {
    method: "POST",
    headers: {
      "x-api-key": key,
      "anthropic-version": "2023-06-01",
      "content-type": "application/json",
    },
    body: JSON.stringify({
      model: "claude-haiku-4-5",
      max_tokens: 400,
      system: SYSTEM_PROMPT,
      messages: [
        {
          role: "user",
          content:
            "Sample webhook payload:\n```json\n" +
            JSON.stringify(sample, null, 2).slice(0, 6000) +
            "\n```\n\nReturn the JSON object now.",
        },
      ],
    }),
  });
  if (!res.ok) {
    throw new Error(`anthropic ${res.status}: ${await res.text()}`);
  }

  const data = (await res.json()) as { content?: { text?: string }[] };
  const text = (data.content?.[0]?.text ?? "").trim();
  const cleaned = text.replace(/^```(?:json)?\s*/i, "").replace(/\s*```$/i, "").trim();
  const parsed = JSON.parse(cleaned) as Partial<TemplateSuggestion>;
  return {
    title: String(parsed.title ?? "{{listener_name}}"),
    body: String(parsed.body ?? "{{raw_body}}"),
    filter: parsed.filter ? String(parsed.filter) : null,
  };
}
