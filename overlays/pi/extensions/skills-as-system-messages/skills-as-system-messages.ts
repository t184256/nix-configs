// Deliver skill loads as system messages, not user messages.

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

function startsWith(message: any, prefix: string): boolean {
  if (!message || message.role !== "user") return false;
  const content = message.content;
  if (typeof content === "string")
    return content.trimStart().startsWith(prefix);
  if (Array.isArray(content)) {
    const first = content.find((block) => block?.type === "text")?.text ?? "";
    return first.trimStart().startsWith(prefix);
  }
  return false;
}

function isSkillLoad(message: any): boolean {
  return startsWith(message, "<skill name=") || startsWith(message, "/skill:");
}

export default function (pi: ExtensionAPI) {
  pi.on("context", async (event) => {
    for (const message of event.messages) {
      if (isSkillLoad(message)) message.role = "system";
    }
  });
}
