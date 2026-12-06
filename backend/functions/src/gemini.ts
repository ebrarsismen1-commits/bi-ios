import { GeminiRequest, answerText } from "./ai";

/** Flash is quick and cheap enough for a photo of a plate or a few sentences of chat. */
export const GEMINI_MODEL = "gemini-3.5-flash-lite";
const ENDPOINT = "https://generativelanguage.googleapis.com/v1beta/models";

/** Why a call gave no answer: Gemini is busy, refused to answer, or something else broke. */
export class GeminiError extends Error {
  constructor(readonly reason: "busy" | "blocked" | "failed", detail: string) {
    super(detail);
  }
}

/**
 * Sends one request and returns the text of the answer. The key goes in a header, never in
 * the URL, so it does not end up in request logs.
 */
export async function generate(
  key: string,
  request: GeminiRequest,
  fetcher: typeof fetch = fetch,
  model: string = GEMINI_MODEL,
): Promise<string> {
  let response: Response;
  try {
    response = await fetcher(`${ENDPOINT}/${model}:generateContent`, {
      method: "POST",
      headers: { "content-type": "application/json", "x-goog-api-key": key },
      body: JSON.stringify(request),
      signal: AbortSignal.timeout(45_000),
    });
  } catch (error) {
    throw new GeminiError("failed", `No response: ${String(error)}`);
  }
  if (response.status === 429 || response.status === 503) {
    throw new GeminiError("busy", `Gemini answered ${response.status}`);
  }
  if (!response.ok) {
    // The body explains the error; it never contains the key.
    throw new GeminiError("failed", `Gemini answered ${response.status}: ${(await response.text()).slice(0, 500)}`);
  }
  const body: unknown = await response.json();
  const text = answerText(body);
  if (!text) throw new GeminiError("blocked", `No text: ${JSON.stringify(body).slice(0, 500)}`);
  return text;
}
