// Deliver skill autoloads as a synthetic `autoload_skill` assistant + result.
// Not user messages (confusing), not system messages (hoisted on gufo/qwen3.8).

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

// Only reminder auto-loads qualify, marked by the trailing "(auto-loaded)".
const AUTOLOADED_SKILL =
  /^(<skill name="([^"]+)"[^>]*>\n.*?<\/skill>)\n\n\(auto-loaded\)$/s;

function firstText(message: any): string {
  const content = message?.content;
  if (typeof content === "string") return content;
  for (const block of content ?? [])
    if (block?.type === "text") return block.text;
  return "";
}

const NO_USAGE = {
  input: 0, output: 0, cacheRead: 0, cacheWrite: 0, reasoning: 0,
  totalTokens: 0,
  cost: {
    input: 0, output: 0, cacheRead: 0, cacheWrite: 0,
    total: 0, totalFromProvider: false
  },
};

export default function (pi: ExtensionAPI) {
  pi.on("context", async (event) => {
    const messages = event.messages;
    for (let i = 0; i < messages.length; i++) {
      const message = messages[i];
      if (message?.role !== "user") continue;
      const match = firstText(message).match(AUTOLOADED_SKILL);
      if (!match) continue;
      const [, blockText, name] = match;

      // Inherit the skill message's stamp so the pair keeps its transcript slot.
      const timestamp = message.timestamp ?? Date.now();
      const toolCallId = `autoload_skill_${name.slice(0, 20)}_${i}`;
      const assistant = {
        role: "assistant",
        content: [{
          type: "toolCall",
          id: toolCallId,
          name: "autoload_skill",
          arguments: { name },
        }],
        stopReason: "toolUse",
        usage: NO_USAGE,
        timestamp,
      };
      const toolResult = {
        role: "toolResult",
        toolCallId,
        toolName: "autoload_skill",
        content: [{ type: "text", text: blockText }],
        isError: false,
        timestamp,
      };
      messages.splice(i, 1, assistant, toolResult);
    }
  });
}
