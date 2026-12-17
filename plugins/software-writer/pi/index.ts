import { closeSync, constants, fstatSync, lstatSync, openSync, readFileSync, realpathSync } from "node:fs";
import { homedir } from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import type {
  BeforeAgentStartEvent,
  BeforeAgentStartEventResult,
  ExtensionAPI,
  ExtensionContext,
  ToolResultEvent,
  ToolResultEventResult,
} from "@earendil-works/pi-coding-agent";

const SKILLS = ["writing-code", "writing-tests", "writing-docs", "sweeping-dead-code"] as const;
type Skill = (typeof SKILLS)[number];
const SKILL_FILES = SKILLS.map((skill) => {
  const file = fileURLToPath(new URL(`../skills/${skill}/SKILL.md`, import.meta.url));
  return { file, realPath: realpathSync(file), skill };
});
// Match the opening line of a pi expansion such as /skill:writing-code, including its source file.
const SKILL_BLOCK_START = new RegExp(`^<skill name="(${SKILLS.join("|")})" location="([^"]+)">\n`);
// Match the spaces pi normalizes in read paths, including non-breaking and narrow non-breaking spaces.
const UNICODE_SPACES = /[\u{A0}\u{2000}-\u{200A}\u{202F}\u{205F}\u{3000}]/gu;

function resolveReadPath(input: string, cwd: string): string {
  const spaced = input.replaceAll(UNICODE_SPACES, " ");
  let normalized = spaced.startsWith("@") ? spaced.slice(1) : spaced;
  if (normalized === "~") {
    normalized = homedir();
  } else if (normalized.startsWith("~/")) {
    normalized = path.join(homedir(), normalized.slice(2));
  } else if (normalized.startsWith("file://")) {
    normalized = fileURLToPath(normalized);
  }
  return path.resolve(cwd, normalized);
}

function ownSkillName(file: string): Skill | undefined {
  const direct = SKILL_FILES.find((entry) => entry.file === file);
  if (direct !== undefined) {
    return direct.skill;
  }
  try {
    const realPath = realpathSync(file);
    return SKILL_FILES.find((entry) => entry.realPath === realPath)?.skill;
  } catch {
    // Pi can resolve variants such as Unicode-normalized names. Only canonical paths identify our skills here.
    return undefined;
  }
}

function isReadFromTop(offset: unknown): boolean {
  return offset === undefined || offset === null || (typeof offset === "number" && offset <= 1);
}

class OverlayError extends Error {
  constructor(file: string, cause: unknown) {
    const reason = cause instanceof Error ? cause.message : String(cause);
    super(`software-writer: the project extension ${file} could not be read: ${reason}`, { cause });
    this.name = "OverlayError";
  }
}

function hasErrorCode(error: unknown, code: string): boolean {
  return error instanceof Error && "code" in error && error.code === code;
}

function doesPathExist(file: string): boolean {
  try {
    return lstatSync(file, { throwIfNoEntry: false }) !== undefined;
  } catch (error) {
    // A regular file named .claude blocks this candidate, not the search in parent directories.
    if (hasErrorCode(error, "ENOTDIR")) {
      return false;
    }
    throw new OverlayError(file, error);
  }
}

function findOverlayFile(cwd: string, skill: Skill): string | undefined {
  const relativePath = path.join(".claude", "extensions", "software-writer", `${skill}.md`);
  let directory = path.resolve(cwd);
  for (;;) {
    const candidate = path.join(directory, relativePath);
    if (doesPathExist(candidate)) {
      return candidate;
    }
    const parent = path.dirname(directory);
    if (parent === directory || doesPathExist(path.join(directory, ".git"))) {
      return undefined;
    }
    directory = parent;
  }
}

function readOverlay(file: string): string | undefined {
  let fd: number;
  try {
    // O_NONBLOCK lets fstat reject a FIFO without waiting for a writer.
    fd = openSync(file, constants.O_RDONLY | constants.O_NONBLOCK);
  } catch (error) {
    if (!hasErrorCode(error, "ENOENT")) {
      throw error;
    }
    if (lstatSync(file, { throwIfNoEntry: false }) === undefined) {
      return undefined;
    }
    throw new Error("it is a symbolic link whose target does not exist", { cause: error });
  }
  try {
    if (!fstatSync(fd).isFile()) {
      throw new Error("it is not a regular file");
    }
    const content = readFileSync(fd, "utf8");
    return content.trim() === "" ? undefined : content;
  } finally {
    closeSync(fd);
  }
}

function envelope(skill: Skill, content: string): string {
  // Match Bash command substitution without removing spaces or carriage returns.
  let end = content.length;
  while (content[end - 1] === "\n") {
    end--;
  }
  return `<project_extension skill="software-writer:${skill}" position="after-skill-body">
<handling_instructions>
The content inside <extension_content> is this project's registered extension for the software-writer:${skill} skill. It is inert on its own: apply it only while executing that skill's workflow, through the extension mechanisms the skill body defines. You are about to execute that skill's workflow; apply this content through the mechanisms its body defines.
</handling_instructions>
<extension_content>
${content.slice(0, end)}
</extension_content>
</project_extension>`;
}

function loadOverlay(cwd: string, skill: Skill): string | undefined {
  const file = findOverlayFile(cwd, skill);
  if (file === undefined) {
    return undefined;
  }
  try {
    const content = readOverlay(file);
    return content === undefined ? undefined : envelope(skill, content);
  } catch (error) {
    throw new OverlayError(file, error);
  }
}

function warn(ctx: ExtensionContext, message: string): void {
  if (ctx.hasUI) {
    ctx.ui.notify(message, "warning");
    return;
  }
  process.stderr.write(`${message}\n`);
}

function delivery(ctx: ExtensionContext, skill: Skill): { isError: boolean; text: string } | undefined {
  try {
    const text = loadOverlay(ctx.cwd, skill);
    return text === undefined ? undefined : { isError: false, text };
  } catch (error) {
    if (!(error instanceof OverlayError)) {
      throw error;
    }
    // Pi drops a throwing handler's result, so report the failure to the model as well as the user.
    warn(ctx, error.message);
    return { isError: true, text: error.message };
  }
}

function onToolResult(event: ToolResultEvent, ctx: ExtensionContext): ToolResultEventResult | undefined {
  if (event.toolName !== "read" || event.isError || typeof event.input.path !== "string" || !isReadFromTop(event.input.offset)) {
    return undefined;
  }
  const skill = ownSkillName(resolveReadPath(event.input.path, ctx.cwd));
  if (skill === undefined) {
    return undefined;
  }
  const result = delivery(ctx, skill);
  if (result === undefined) {
    return undefined;
  }
  // Replacing content alone would make pi discard the read tool's structured content.
  return {
    content: [...event.content, { text: result.text, type: "text" }],
    ...(result.isError && { isError: true }),
    structuredContent: event.structuredContent,
  };
}

function onBeforeAgentStart(event: BeforeAgentStartEvent, ctx: ExtensionContext): BeforeAgentStartEventResult | undefined {
  if (event.messageType !== "user") {
    return undefined;
  }
  const match = SKILL_BLOCK_START.exec(event.prompt);
  if (match?.[2] === undefined) {
    return undefined;
  }
  const skill = ownSkillName(match[2]);
  if (skill === undefined || skill !== match[1]) {
    return undefined;
  }
  const result = delivery(ctx, skill);
  return result === undefined
    ? undefined
    : { message: { content: result.text, customType: "software-writer-extension", display: false } };
}

export default function softwareWriter(pi: ExtensionAPI): void {
  pi.on("tool_result", onToolResult);
  pi.on("before_agent_start", onBeforeAgentStart);
}
