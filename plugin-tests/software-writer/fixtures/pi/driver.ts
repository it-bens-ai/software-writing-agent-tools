// Scripted model for pi_e2e.bats. Record what pi sends the model before answering each turn.
import { appendFileSync } from "node:fs";
import {
  fauxAssistantMessage,
  fauxProvider,
  type FauxResponseFactory,
  fauxText,
  fauxToolCall,
  getSystemMessageText,
  type Message,
} from "@earendil-works/pi-ai";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

function requiredEnvironmentVariable(name: string): string {
  const value = process.env[name];
  if (value === undefined || value === "") {
    throw new Error(`driver.ts: ${name} must be set`);
  }
  return value;
}

const SCENARIO = requiredEnvironmentVariable("SCENARIO");
const SKILL = requiredEnvironmentVariable("SKILL");
const TRACE = requiredEnvironmentVariable("TRACE");

// Read the path pi advertised, not a path inferred from the package layout.
function skillLocation(messages: Message[]): string {
  const system = messages[0];
  if (system?.role !== "system") {
    throw new Error("driver.ts: expected a leading system message");
  }
  const entry = getSystemMessageText(system)
    .split("</skill>")
    .find((block) => block.includes(`<name>${SKILL}</name>`));
  const location = entry?.match(/<location>([^<]+)<\/location>/u)?.[1];
  if (location === undefined) {
    throw new Error(`driver.ts: the system prompt lists no location for ${SKILL}`);
  }
  return location
    .replaceAll("&apos;", "'")
    .replaceAll("&quot;", '"')
    .replaceAll("&lt;", "<")
    .replaceAll("&gt;", ">")
    .replaceAll("&amp;", "&");
}

type Turn = (path: string) => ReturnType<typeof fauxAssistantMessage>;

const done: Turn = () => fauxAssistantMessage(fauxText("done"));

const SCENARIOS: Record<string, Turn[]> = {
  read: [
    (path) => fauxAssistantMessage(fauxToolCall("read", { path }, { id: "read-skill" })),
    (path) => fauxAssistantMessage(fauxToolCall("read", { offset: 2, path }, { id: "read-skill-continuation" })),
    done,
  ],
  // Pi expands /skill:<name> before the first request.
  skill: [done],
};

const turns = SCENARIOS[SCENARIO];
if (turns === undefined || !Object.hasOwn(SCENARIOS, SCENARIO)) {
  throw new Error(`driver.ts: unknown SCENARIO ${SCENARIO}`);
}

const responses: FauxResponseFactory[] = turns.map((turn) => (context) => {
  appendFileSync(TRACE, `${JSON.stringify(context.messages)}\n`);
  return turn(skillLocation(context.messages));
});

export default function driver(pi: ExtensionAPI): void {
  const faux = fauxProvider();
  faux.setResponses(responses);
  pi.registerProvider(faux.provider);
}
