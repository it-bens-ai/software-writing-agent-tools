import { accessSync, closeSync, constants, fstatSync, lstatSync, openSync, readFileSync, realpathSync, statSync } from "node:fs";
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
// Match the opening line of a pi expansion such as /skill:writing-code, including its source file,
// for example `<skill name="writing-code" location="/…/skills/writing-code/SKILL.md">` and its line break.
const SKILL_BLOCK_START = new RegExp(`^<skill name="(${SKILLS.join("|")})" location="([^"]+)">\n`);
// Extension roots in precedence order. The first root that holds EXTENSION_SUBDIRECTORY serves every skill.
const EXTENSION_ROOTS = [".agents", ".pi", ".claude"] as const;
const EXTENSION_SUBDIRECTORY = path.join("extensions", "software-writer");
// Match the spaces pi normalizes in read paths, including non-breaking and narrow non-breaking spaces.
const UNICODE_SPACES = /[\u{A0}\u{2000}-\u{200A}\u{202F}\u{205F}\u{3000}]/gu;

// Mirrors pi's read-path normalization so every spelling pi accepts identifies the same SKILL.md.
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

// Pi starts a read at the first line for any offset up to 1.
function isReadFromTop(offset: unknown): boolean {
  return offset === undefined || offset === null || (typeof offset === "number" && offset <= 1);
}

class ExtensionFileError extends Error {
  constructor(file: string, cause: unknown) {
    const reason = cause instanceof Error ? cause.message : String(cause);
    super(`software-writer: the project extension ${file} could not be read: ${reason}`, { cause });
    this.name = "ExtensionFileError";
  }
}

function hasErrorCode(error: unknown, code: string): boolean {
  return error instanceof Error && "code" in error && error.code === code;
}

function doesPathExist(file: string): boolean {
  try {
    return lstatSync(file, { throwIfNoEntry: false }) !== undefined;
  } catch (error) {
    throw new ExtensionFileError(file, error);
  }
}

function isDirectory(directory: string): boolean {
  try {
    const stats = statSync(directory, { throwIfNoEntry: false });
    if (stats === undefined) {
      // A dangling symlink at the root, `extensions`, or the directory itself breaks the path.
      const parts = [path.dirname(path.dirname(directory)), path.dirname(directory), directory];
      const dangling = parts.find(
        (part) =>
          lstatSync(part, { throwIfNoEntry: false })?.isSymbolicLink() === true &&
          statSync(part, { throwIfNoEntry: false }) === undefined,
      );
      if (dangling !== undefined) {
        throw new Error(`${dangling} is a symbolic link whose target does not exist`);
      }
      return false;
    }
    if (!stats.isDirectory()) {
      return false;
    }
    // An unsearchable directory would hide its files, so it counts as a lookup error, as in the hook.
    accessSync(directory, constants.X_OK);
    return true;
  } catch (error) {
    // A regular file named like a root blocks this candidate, not the search in parent directories.
    if (hasErrorCode(error, "ENOTDIR")) {
      return false;
    }
    throw new ExtensionFileError(directory, error);
  }
}

// In root precedence order. A root that cannot be checked throws only before the first extension
// directory is found; after it, the root cannot be chosen, so it is left out.
function extensionDirectoriesIn(directory: string): string[] {
  const found: string[] = [];
  for (const root of EXTENSION_ROOTS) {
    const candidate = path.join(directory, root, EXTENSION_SUBDIRECTORY);
    try {
      if (isDirectory(candidate)) {
        found.push(candidate);
      }
    } catch (error) {
      if (found.length === 0) {
        throw error;
      }
    }
  }
  return found;
}

// The nearest directory with an extension directory wins; the search stops at the git root.
function findExtensionDirectories(cwd: string): string[] {
  let directory = path.resolve(cwd);
  for (;;) {
    const found = extensionDirectoriesIn(directory);
    if (found.length > 0) {
      return found;
    }
    const parent = path.dirname(directory);
    if (parent === directory || doesPathExist(path.join(directory, ".git"))) {
      return [];
    }
    directory = parent;
  }
}

function readExtensionFile(file: string): string | undefined {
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

function warn(ctx: ExtensionContext, message: string): void {
  if (ctx.hasUI) {
    ctx.ui.notify(message, "warning");
    return;
  }
  process.stderr.write(`${message}\n`);
}

function loadExtensionFile(ctx: ExtensionContext, skill: Skill): string | undefined {
  const [directory, ...ignored] = findExtensionDirectories(ctx.cwd);
  if (directory === undefined) {
    return undefined;
  }
  if (ignored.length > 0) {
    warn(
      ctx,
      `software-writer: extension directories found at ${[directory, ...ignored].join(", ")}; using ${directory}. Remove the others.`,
    );
  }
  const file = path.join(directory, `${skill}.md`);
  try {
    const content = readExtensionFile(file);
    return content === undefined ? undefined : envelope(skill, content);
  } catch (error) {
    throw new ExtensionFileError(file, error);
  }
}

// Pi discards a throwing handler's result, so an extension file failure warns the user and returns the same error text for the model.
function delivery(ctx: ExtensionContext, skill: Skill): { isError: boolean; text: string } | undefined {
  try {
    const text = loadExtensionFile(ctx, skill);
    return text === undefined ? undefined : { isError: false, text };
  } catch (error) {
    if (!(error instanceof ExtensionFileError)) {
      throw error;
    }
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
