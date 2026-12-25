import type { Ask, Question } from "../src/model.ts";

/** The parts of a JPEG that say how big it is. Enough for every check here. */
export function jpeg(width = 768, height = 1024, extra = 0): string {
  const bytes = Buffer.concat([
    Buffer.from([0xff, 0xd8, 0xff, 0xe0, 0x00, 0x04, 0x00, 0x00]),
    Buffer.from([0xff, 0xc0, 0x00, 0x0b, 0x08, height >> 8, height & 255, width >> 8, width & 255, 0x01, 0x01, 0x11, 0x00]),
    Buffer.alloc(extra),
    Buffer.from([0xff, 0xd9]),
  ]);
  return bytes.toString("base64");
}

/** Stands in for the model: gives a fixed answer and remembers the question. */
export function fakeAsk(answer: unknown): Ask & { asked: Question<unknown>[] } {
  const asked: Question<unknown>[] = [];
  const ask = async <Answer>(question: Question<Answer>): Promise<Answer> => {
    asked.push(question as Question<unknown>);
    // Goes through the schema, like a real answer.
    return question.answer.parse(typeof answer === "function" ? answer() : answer);
  };
  return Object.assign(ask, { asked });
}

export const install = "0123456789abcdef0123456789abcdef";
