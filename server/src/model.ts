import Anthropic from "@anthropic-ai/sdk";
import { betaZodOutputFormat } from "@anthropic-ai/sdk/helpers/beta/zod";
import type { z } from "zod";

import type { Photo } from "./photo.ts";

export type Question<Answer> = {
  /** Says what to do. The same for every request, so it can be cached. */
  instructions: string;
  /** Text and photos, in the order they should be read. */
  parts: (string | Photo)[];
  answer: z.ZodType<Answer>;
  effort: "low" | "medium" | "high";
  maxTokens: number;
};

/** Asks a question about photos. Throws a {@link NoAnswer} when there is none. */
export type Ask = <Answer>(question: Question<Answer>) => Promise<Answer>;

export class NoAnswer extends Error {}

/** The model used when PAL_MODEL is not set. */
export const defaultModel = "claude-opus-5-6";

export function createAsk(options: { model: string; client?: Anthropic }): Ask {
  const client = options.client ?? new Anthropic({ maxRetries: 1, timeout: 40_000 });
  return async (question) => {
    try {
      const reply = await client.beta.messages.parse({
        model: options.model,
        max_tokens: question.maxTokens,
        // When a safety check declines a request by mistake, a second model
        // looks at it within the same call.
        betas: ["server-side-fallback-2026-07-01"],
        fallbacks: "default",
        system: [{ type: "text", text: question.instructions, cache_control: { type: "ephemeral" } }],
        messages: [
          {
            role: "user",
            content: question.parts.map((part) =>
              typeof part === "string"
                ? { type: "text" as const, text: part }
                : {
                    type: "image" as const,
                    source: { type: "base64" as const, media_type: "image/jpeg" as const, data: part.base64 },
                  },
            ),
          },
        ],
        output_config: { effort: question.effort, format: betaZodOutputFormat(question.answer) },
      });
      if (reply.stop_reason !== "end_turn" || !reply.parsed_output) {
        throw new NoAnswer(`Stopped: ${reply.stop_reason}`);
      }
      return reply.parsed_output;
    } catch (error) {
      if (error instanceof NoAnswer) throw error;
      // Never the message: it could repeat part of the request.
      if (error instanceof Anthropic.APIError) {
        throw new NoAnswer(`${error.constructor.name} ${error.status ?? ""}`.trim());
      }
      if (error instanceof Anthropic.AnthropicError) {
        throw new NoAnswer(error.message.startsWith("Failed to parse") ? "Unreadable answer" : "Not sent, check the API key");
      }
      throw error;
    }
  };
}
