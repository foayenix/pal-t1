import assert from "node:assert/strict";
import { test } from "node:test";

import Anthropic from "@anthropic-ai/sdk";
import { z } from "zod";

import { nameEquipment } from "../src/equipment.ts";
import { comparePhotos } from "../src/check-in.ts";
import { createAsk, NoAnswer } from "../src/model.ts";
import type { Photo } from "../src/photo.ts";
import { jpeg } from "./helpers.ts";

const photo: Photo = { base64: jpeg(), width: 768, height: 1024 };

type Sent = {
  model: string;
  fallbacks: unknown;
  system: { text: string; cache_control: unknown }[];
  messages: { content: { type: string; source?: { data: string; media_type: string } }[] }[];
  output_config: { effort: string; format: { type: string; schema: Record<string, unknown> } };
};

/** A client that talks to `reply` in place of the network. */
function clientWith(reply: () => { status?: number; stop?: string; text?: string }) {
  const sent: { body: Sent; beta: string | null }[] = [];
  const client = new Anthropic({
    apiKey: "test",
    maxRetries: 0,
    fetch: async (_url, init) => {
      const headers = new Headers(init?.headers);
      sent.push({ body: JSON.parse(String(init?.body)) as Sent, beta: headers.get("anthropic-beta") });
      const { status = 200, stop = "end_turn", text } = reply();
      const body =
        status === 200
          ? {
              id: "msg_1",
              type: "message",
              role: "assistant",
              model: "test",
              content: text === undefined ? [] : [{ type: "text", text, citations: null }],
              stop_reason: stop,
              stop_sequence: null,
              usage: { input_tokens: 1, output_tokens: 1 },
            }
          : { type: "error", error: { type: "api_error", message: "secret detail" } };
      return Response.json(body, { status });
    },
  });
  return { client, sent };
}

/** Every keyword in a schema, to compare with what the API accepts. */
function keywords(schema: unknown, inProperties = false): string[] {
  if (Array.isArray(schema)) return schema.flatMap((item) => keywords(item));
  if (typeof schema !== "object" || schema === null) return [];
  return Object.entries(schema).flatMap(([key, value]) => [
    ...(inProperties ? [] : [key]),
    ...(key === "enum" || key === "required" ? [] : keywords(value, key === "properties" && !inProperties)),
  ]);
}

test("sends the photo, the instructions and a schema the API accepts", async () => {
  const { client, sent } = clientWith(() => ({
    text: JSON.stringify({ match: "sure", equipment: ["leg_press"], other: null }),
  }));
  const ask = createAsk({ model: "some-model", client });
  assert.equal((await nameEquipment(ask, photo)).match, "sure");
  const { body, beta } = sent[0]!;
  assert.equal(body.model, "some-model");
  assert.equal(body.fallbacks, "default");
  assert.match(beta ?? "", /server-side-fallback-2026-07-01/);
  assert.deepEqual(body.system[0]!.cache_control, { type: "ephemeral" });
  assert.equal(body.messages[0]!.content[0]!.source!.data, photo.base64);
  assert.equal(body.messages[0]!.content[0]!.source!.media_type, "image/jpeg");
  assert.equal(body.output_config.effort, "low");
  assert.equal(body.output_config.format.type, "json_schema");

  const other = clientWith(() => ({ text: JSON.stringify({ comparable: true, tips: [], areas: [] }) }));
  await comparePhotos(createAsk({ model: "some-model", client: other.client }), [{ pose: "front", before: photo, after: photo }], 60);
  const allowed = new Set(["type", "properties", "required", "additionalProperties", "items", "enum", "anyOf", "$schema", "description"]);
  for (const request of [body, other.sent[0]!.body]) {
    const used = keywords(request.output_config.format.schema);
    assert.deepEqual(used.filter((word) => !allowed.has(word)), []);
  }
});

test("anything but a finished answer that fits counts as no answer", async () => {
  const question = {
    instructions: "Look.",
    parts: ["?"],
    answer: z.object({ ok: z.boolean() }),
    effort: "low" as const,
    maxTokens: 100,
  };
  const outcome = async (reply: Parameters<typeof clientWith>[0]) => {
    const ask = createAsk({ model: "some-model", client: clientWith(reply).client });
    return ask(question).then(
      () => assert.fail("expected no answer"),
      (error: unknown) => {
        assert.ok(error instanceof NoAnswer);
        assert.doesNotMatch(error.message, /secret/);
        return error.message;
      },
    );
  };
  assert.equal(await outcome(() => ({ stop: "refusal" })), "Stopped: refusal");
  assert.equal(await outcome(() => ({ stop: "schema_enforcement_failed" })), "Stopped: schema_enforcement_failed");
  assert.equal(await outcome(() => ({ stop: "max_tokens", text: '{"ok":' })), "Unreadable answer");
  assert.equal(await outcome(() => ({ text: '{"ok":"yes"}' })), "Unreadable answer");
  assert.equal(await outcome(() => ({ status: 429 })), "RateLimitError 429");
  assert.equal(await outcome(() => ({ status: 401 })), "AuthenticationError 401");
  assert.equal(await outcome(() => ({ status: 500 })), "InternalServerError 500");
});
