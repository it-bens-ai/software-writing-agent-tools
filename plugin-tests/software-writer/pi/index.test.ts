import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { chmodSync, lstatSync, mkdirSync, symlinkSync, writeFileSync } from "node:fs";
import { homedir } from "node:os";
import path from "node:path";
import test, { type TestContext } from "node:test";
import { fileURLToPath, pathToFileURL } from "node:url";
import { createReadTool, type ToolResultEvent } from "@earendil-works/pi-coding-agent";
import softwareWriter from "../../../plugins/software-writer/pi/index.ts";
import { type Handler, registerOnFakePi } from "./fake-pi.ts";
import { makeTemporaryDirectory } from "./temporary-directory.ts";

const PLUGINS_DIR = fileURLToPath(new URL("../../../plugins", import.meta.url));
const SKILLS = ["writing-code", "writing-tests", "writing-docs", "sweeping-dead-code"];
const SETUP_SKILL = "setting-up-software-writer-extension";
const SETUP_SKILL_FILE = path.join(
  PLUGINS_DIR,
  "software-writer-extension-setup",
  "skills",
  SETUP_SKILL,
  "SKILL.md",
);
const ROOTS = [".agents", ".pi", ".claude"];
const CONTENT = "## Post-Step-1\n\nCheck project conventions.";
const isRoot = typeof process.getuid === "function" && process.getuid() === 0;

interface Notification {
  level: string;
  message: string;
}

interface FakeContext {
  ctx: { cwd: string; hasUI: boolean; ui: { notify: (message: string, level: string) => void } };
  notifications: Notification[];
}

function makeContext(cwd: string, hasUI = true): FakeContext {
  const notifications: Notification[] = [];
  return {
    ctx: {
      cwd,
      hasUI,
      ui: {
        notify: (message, level) => {
          notifications.push({ level, message });
        },
      },
    },
    notifications,
  };
}

function captureStderr(t: TestContext): string[] {
  const written: string[] = [];
  t.mock.method(process.stderr, "write", (chunk: string) => {
    written.push(chunk);
    return true;
  });
  return written;
}

function handler(name: string): Handler {
  const found = registerOnFakePi(softwareWriter).handlers.get(name);
  if (found === undefined) {
    throw new Error(`the extension registered no ${name} handler`);
  }
  return found;
}

function skillFile(skill: string): string {
  return path.join(PLUGINS_DIR, "software-writer", "skills", skill, "SKILL.md");
}

function extensionDirectory(directory: string, root = ".agents"): string {
  return path.join(directory, root, "extensions", "software-writer");
}

function extensionFile(directory: string, skill: string, root = ".agents"): string {
  return path.join(extensionDirectory(directory, root), `${skill}.md`);
}

function writeExtension(directory: string, skill: string, content: string, root = ".agents"): void {
  mkdirSync(extensionDirectory(directory, root), { recursive: true });
  writeFileSync(extensionFile(directory, skill, root), content);
}

function rootsWarning(chosen: string, ...others: string[]): string {
  return `software-writer: extension directories found at ${[chosen, ...others].join(", ")}; using ${chosen}. Remove the others.`;
}

function makeProject(t: TestContext, skill: string, content: string | undefined): string {
  const project = path.join(makeTemporaryDirectory(t), "project");
  mkdirSync(path.join(project, ".git"), { recursive: true });
  if (content !== undefined) {
    writeExtension(project, skill, content);
  }
  return project;
}

function makeOtherSkill(project: string, skill: string): string {
  const file = path.join(project, ".pi", "skills", skill, "SKILL.md");
  mkdirSync(path.dirname(file), { recursive: true });
  writeFileSync(file, `---\nname: ${skill}\ndescription: Another skill\n---\n`);
  return file;
}

async function readEvent(cwd: string, input: { offset?: null | number; path: string }): Promise<ToolResultEvent> {
  const result = await createReadTool(cwd).execute("call-1", input as { offset?: number; path: string });
  return {
    content: result.content,
    details: result.details,
    input,
    isError: false,
    structuredContent: result.structuredContent,
    toolCallId: "call-1",
    toolName: "read",
    type: "tool_result",
  };
}

function skillBlockPrompt(name: string, location: string): string {
  return `<skill name="${name}" location="${location}">\nReferences are relative to ${path.dirname(location)}.\n\nbody\n</skill>`;
}

function userPromptEvent(prompt: string): Record<string, unknown> {
  return { messageType: "user", prompt, systemPrompt: "", systemPromptOptions: {}, type: "before_agent_start" };
}

function expectedEnvelope(skill: string, content: string): string {
  return `<project_extension skill="software-writer:${skill}" position="after-skill-body">
<handling_instructions>
The content inside <extension_content> is this project's registered extension for the software-writer:${skill} skill. It is inert on its own: apply it only while executing that skill's workflow, through the extension mechanisms the skill body defines. You are about to execute that skill's workflow; apply this content through the mechanisms its body defines.
</handling_instructions>
<extension_content>
${content}
</extension_content>
</project_extension>`;
}

function expectedRead(event: ToolResultEvent, text: string): object {
  return {
    content: [...event.content, { text, type: "text" }],
    structuredContent: event.structuredContent,
  };
}

function hiddenMessage(content: string): object {
  return { message: { content, customType: "software-writer-extension", display: false } };
}

// Mirrors the extension: a path that cannot be reached counts as absent.
function doesPathExist(candidate: string): boolean {
  try {
    return lstatSync(candidate, { throwIfNoEntry: false }) !== undefined;
  } catch {
    return false;
  }
}

function ancestorLookupBlocker(directory: string): string | undefined {
  for (let current = path.dirname(directory); ; current = path.dirname(current)) {
    for (const candidate of [path.join(current, ".git"), ...ROOTS.map((root) => extensionDirectory(current, root))]) {
      if (doesPathExist(candidate)) {
        return candidate;
      }
    }
    if (path.dirname(current) === current) {
      return undefined;
    }
  }
}

async function bothHandlers(
  cwd: string,
  skill: string,
  event: ToolResultEvent,
  hasUI = true,
): Promise<{ notifications: Notification[]; prompt: unknown; read: unknown }> {
  const { ctx, notifications } = makeContext(cwd, hasUI);
  const file = skillFile(skill);
  const read = await handler("tool_result")(event, ctx);
  const prompt = await handler("before_agent_start")(userPromptEvent(skillBlockPrompt(skill, file)), ctx);
  return { notifications, prompt, read };
}

async function eachHandler(
  cwd: string,
  skill: string,
  event: ToolResultEvent,
): Promise<{ prompt: unknown; promptNotifications: Notification[]; read: unknown; readNotifications: Notification[] }> {
  const forRead = makeContext(cwd);
  const forPrompt = makeContext(cwd);
  const promptEvent = userPromptEvent(skillBlockPrompt(skill, skillFile(skill)));
  const read = await handler("tool_result")(event, forRead.ctx);
  const prompt = await handler("before_agent_start")(promptEvent, forPrompt.ctx);
  return { prompt, promptNotifications: forPrompt.notifications, read, readNotifications: forRead.notifications };
}

for (const skill of SKILLS) {
  const file = skillFile(skill);
  const prompt = skillBlockPrompt(skill, file);
  const envelope = expectedEnvelope(skill, CONTENT);

  for (const { label, readPath } of [
    { label: "an absolute path", readPath: () => file },
    { label: "a relative path", readPath: (project: string) => path.relative(project, file) },
    { label: "an @-prefixed path", readPath: () => `@${file}` },
    { label: "a file URL", readPath: () => pathToFileURL(file).href },
    {
      label: "a file URL with a percent-encoded hyphen",
      readPath: () =>
        `${pathToFileURL(path.join(PLUGINS_DIR, "software-writer")).href}/skills/${skill.replace("-", "%2D")}/SKILL.md`,
    },
    { label: "a ~ path", readPath: () => `~/${path.relative(homedir(), file)}` },
  ]) {
    test(`a read of ${skill}/SKILL.md by ${label} keeps structured content with one appended envelope`, async (t) => {
      const project = makeProject(t, skill, CONTENT);
      const event = await readEvent(project, { path: readPath(project) });
      const { ctx, notifications } = makeContext(project);
      const expected = expectedRead(event, envelope);

      const result = await handler("tool_result")(event, ctx);

      assert.deepEqual(result, expected);
      assert.notEqual(event.structuredContent, undefined);
      assert.deepEqual(notifications, []);
    });
  }

  for (const { label, linkName } of [
    { label: "a symlinked directory", linkName: "skill link" },
    { label: "a symlink with a non-breaking space in the read path", linkName: "skill\u{A0}link" },
  ]) {
    test(`a read of ${skill}/SKILL.md through ${label} gets its envelope`, async (t) => {
      const project = makeProject(t, skill, CONTENT);
      symlinkSync(path.dirname(file), path.join(project, "skill link"));
      const event = await readEvent(project, { path: path.join(project, linkName, "SKILL.md") });
      const { ctx } = makeContext(project);

      const result = await handler("tool_result")(event, ctx);

      assert.deepEqual(result, expectedRead(event, envelope));
    });
  }

  test(`a read of ${skill}/SKILL.md gets the envelope the Claude Code hook builds, byte for byte`, async (t) => {
    const body = "  ## Post-Step-1\r\n\r\n\tIndented with a tab.\n    Leading spaces, trailing tab\t\r";
    const content = `${body}\n\n\n\n`;
    const project = makeProject(t, skill, content);
    const hookOutput = execFileSync(
      // eslint-disable-next-line sonarjs/no-os-command-from-path -- bash lives in a different directory per platform.
      "bash",
      [path.join(PLUGINS_DIR, "software-writer", "hooks", "scripts", "inject-extension.sh"), "post-tool-use"],
      {
        encoding: "utf8",
        env: { ...process.env, CLAUDE_PROJECT_DIR: project },
        input: JSON.stringify({ tool_input: { skill: `software-writer:${skill}` } }),
        timeout: 5000,
      },
    );
    const hookJson = JSON.parse(hookOutput) as { hookSpecificOutput: { additionalContext: unknown } };
    const hookEnvelope = hookJson.hookSpecificOutput.additionalContext;
    const event = await readEvent(project, { path: file });
    const { ctx } = makeContext(project);

    const result = await handler("tool_result")(event, ctx);

    assert.equal(typeof hookEnvelope, "string");
    assert.deepEqual(result, expectedRead(event, hookEnvelope as string));
    assert.ok((hookEnvelope as string).includes(`<extension_content>\n${body}\n</extension_content>`));
  });

  test(`with all four extensions present, a read of ${skill}/SKILL.md gets only its own extension`, async (t) => {
    const project = makeProject(t, skill, undefined);
    for (const name of SKILLS) {
      writeExtension(project, name, `Rules for ${name}`);
    }
    const event = await readEvent(project, { path: file });
    const { ctx } = makeContext(project);

    const result = await handler("tool_result")(event, ctx);

    assert.deepEqual(result, expectedRead(event, expectedEnvelope(skill, `Rules for ${skill}`)));
  });

  // eslint-disable-next-line unicorn/no-null -- pi accepts an explicit null offset separately from an omitted offset.
  for (const offset of [null, -1, 0, 1]) {
    test(`a read of ${skill}/SKILL.md with offset ${String(offset)} gets its envelope`, async (t) => {
      const project = makeProject(t, skill, CONTENT);
      const event = await readEvent(project, { offset, path: file });
      const { ctx } = makeContext(project);

      const result = await handler("tool_result")(event, ctx);

      assert.deepEqual(result, expectedRead(event, envelope));
    });
  }

  test(`a continuation read of ${skill}/SKILL.md is left unchanged`, async (t) => {
    const project = makeProject(t, skill, CONTENT);
    const event = await readEvent(project, { offset: 2, path: file });
    const { ctx } = makeContext(project);

    const result = await handler("tool_result")(event, ctx);

    assert.equal(result, undefined);
  });

  for (const { label, readPath } of [
    { label: "another file", readPath: () => path.join(PLUGINS_DIR, "software-writer", "README.md") },
    {
      label: "the setup plugin's SKILL.md",
      readPath: (project: string) => {
        writeExtension(project, SETUP_SKILL, CONTENT);
        return SETUP_SKILL_FILE;
      },
    },
    { label: "a same-name skill elsewhere", readPath: (project: string) => makeOtherSkill(project, skill) },
  ]) {
    test(`a read of ${label} gets no ${skill} extension`, async (t) => {
      const project = makeProject(t, skill, CONTENT);
      const event = await readEvent(project, { path: readPath(project) });
      const { ctx } = makeContext(project);

      const result = await handler("tool_result")(event, ctx);

      assert.equal(result, undefined);
    });
  }

  test(`a write result for ${skill}/SKILL.md is left unchanged`, async (t) => {
    const project = makeProject(t, skill, CONTENT);
    const event = {
      content: [{ text: "Wrote SKILL.md", type: "text" }],
      input: { content: "x", path: file },
      isError: false,
      toolCallId: "call-1",
      toolName: "write",
      type: "tool_result",
    };
    const { ctx } = makeContext(project);

    const result = await handler("tool_result")(event, ctx);

    assert.equal(result, undefined);
  });

  test(`a read result without a string path gets no ${skill} extension`, async (t) => {
    const project = makeProject(t, skill, CONTENT);
    const event = { ...(await readEvent(project, { path: file })), input: { path: [file] } };
    const { ctx } = makeContext(project);

    const result = await handler("tool_result")(event, ctx);

    assert.equal(result, undefined);
  });

  test(`an errored read of ${skill}/SKILL.md is left unchanged`, async (t) => {
    const project = makeProject(t, skill, CONTENT);
    const event = { ...(await readEvent(project, { path: file })), isError: true };
    const { ctx } = makeContext(project);

    const result = await handler("tool_result")(event, ctx);

    assert.equal(result, undefined);
  });

  test(`/skill:${skill} gets its exact envelope as a hidden message`, async (t) => {
    const project = makeProject(t, skill, CONTENT);
    const { ctx, notifications } = makeContext(project);

    const result = await handler("before_agent_start")(userPromptEvent(prompt), ctx);

    assert.deepEqual(result, hiddenMessage(envelope));
    assert.deepEqual(notifications, []);
  });

  test(`/skill:${skill} expanded through a symlinked directory gets its envelope`, async (t) => {
    const project = makeProject(t, skill, CONTENT);
    const link = path.join(project, "skill-link");
    symlinkSync(path.dirname(file), link);
    const event = userPromptEvent(skillBlockPrompt(skill, path.join(link, "SKILL.md")));
    const { ctx } = makeContext(project);

    const result = await handler("before_agent_start")(event, ctx);

    assert.deepEqual(result, hiddenMessage(envelope));
  });

  const other = SKILLS.find((name) => name !== skill)!;
  for (const { label, text } of [
    { label: "plain text", text: `Use ${skill} here.` },
    { label: "a skill block after plain text", text: `See ${prompt}` },
    { label: "a missing line break after the opening tag", text: prompt.replace(">\n", "> ") },
    { label: "another own skill's location", text: skillBlockPrompt(skill, skillFile(other)) },
  ]) {
    test(`a ${skill} prompt with ${label} gets no message`, async (t) => {
      const project = makeProject(t, skill, CONTENT);
      writeExtension(project, other, "Other rules");
      const { ctx } = makeContext(project);

      const result = await handler("before_agent_start")(userPromptEvent(text), ctx);

      assert.equal(result, undefined);
    });
  }

  test(`a ${skill} block with a missing source file gets no message`, async (t) => {
    const project = makeProject(t, skill, CONTENT);
    const event = userPromptEvent(skillBlockPrompt(skill, path.join(project, skill, "SKILL.md")));
    const { ctx } = makeContext(project);

    const result = await handler("before_agent_start")(event, ctx);

    assert.equal(result, undefined);
  });

  test(`/skill:${skill} expanded from another location gets no message`, async (t) => {
    const project = makeProject(t, skill, CONTENT);
    const event = userPromptEvent(skillBlockPrompt(skill, makeOtherSkill(project, skill)));
    const { ctx } = makeContext(project);

    const result = await handler("before_agent_start")(event, ctx);

    assert.equal(result, undefined);
  });

  test(`the setup skill block gets no ${skill} extension`, async (t) => {
    const project = makeProject(t, skill, CONTENT);
    writeExtension(project, SETUP_SKILL, CONTENT);
    const event = userPromptEvent(skillBlockPrompt(SETUP_SKILL, SETUP_SKILL_FILE));
    const { ctx, notifications } = makeContext(project);

    const result = await handler("before_agent_start")(event, ctx);

    assert.equal(result, undefined);
    assert.deepEqual(notifications, []);
  });

  test(`a custom message containing the ${skill} block gets no extension`, async (t) => {
    const project = makeProject(t, skill, CONTENT);
    const event = {
      message: { content: prompt, customType: "other", display: true, role: "custom", timestamp: 0 },
      messageType: "custom",
      type: "before_agent_start",
    };
    const { ctx, notifications } = makeContext(project);

    const result = await handler("before_agent_start")(event, ctx);

    assert.equal(result, undefined);
    assert.deepEqual(notifications, []);
  });

  for (const { content, label } of [
    { content: undefined, label: "missing" },
    { content: " \t\n\n", label: "whitespace-only" },
  ]) {
    test(`both handlers silently ignore a ${label} extension for ${skill}`, async (t) => {
      const project = makeProject(t, skill, content);
      const event = await readEvent(project, { path: file });

      const result = await bothHandlers(project, skill, event);

      assert.deepEqual(result, { notifications: [], prompt: undefined, read: undefined });
    });

    test(`without a UI, both handlers silently ignore a ${label} extension for ${skill}`, async (t) => {
      const project = makeProject(t, skill, content);
      const event = await readEvent(project, { path: file });
      const written = captureStderr(t);

      const result = await bothHandlers(project, skill, event, false);

      t.mock.restoreAll();
      assert.deepEqual(written, []);
      assert.deepEqual(result, { notifications: [], prompt: undefined, read: undefined });
    });
  }

  for (const { arrange, label, reason, skip } of [
    {
      arrange: (target: string): void => { mkdirSync(target); },
      label: "a directory",
      reason: () => "it is not a regular file",
      skip: false,
    },
    {
      arrange: (target: string): void => { symlinkSync(path.join(path.dirname(target), "missing.md"), target); },
      label: "a dangling symlink",
      reason: () => "it is a symbolic link whose target does not exist",
      skip: false,
    },
    {
      arrange: (target: string): void => {
        writeFileSync(target, CONTENT);
        chmodSync(target, 0o000);
      },
      label: "an unreadable file",
      reason: (target: string) => `EACCES: permission denied, open '${target}'`,
      skip: isRoot,
    },
  ]) {
    test(`a read of ${skill}/SKILL.md returns an error with a warning when the extension is ${label}`, { skip }, async (t) => {
      const project = makeProject(t, skill, undefined);
      const target = extensionFile(project, skill);
      mkdirSync(path.dirname(target), { recursive: true });
      arrange(target);
      const event = await readEvent(project, { path: file });
      const { ctx, notifications } = makeContext(project);
      const text = `software-writer: the project extension ${target} could not be read: ${reason(target)}`;

      const result = await handler("tool_result")(event, ctx);

      assert.deepEqual(result, { ...expectedRead(event, text), isError: true });
      assert.deepEqual(notifications, [{ level: "warning", message: text }]);
    });

    test(`/skill:${skill} reports a hidden error with a warning when the extension is ${label}`, { skip }, async (t) => {
      const project = makeProject(t, skill, undefined);
      const target = extensionFile(project, skill);
      mkdirSync(path.dirname(target), { recursive: true });
      arrange(target);
      const { ctx, notifications } = makeContext(project);
      const text = `software-writer: the project extension ${target} could not be read: ${reason(target)}`;

      const result = await handler("before_agent_start")(userPromptEvent(prompt), ctx);

      assert.deepEqual(result, hiddenMessage(text));
      assert.deepEqual(notifications, [{ level: "warning", message: text }]);
    });
  }

  test(`without a UI, an unusable ${skill} extension returns a read error and warns on stderr`, async (t) => {
    const project = makeProject(t, skill, undefined);
    const target = extensionFile(project, skill);
    mkdirSync(target, { recursive: true });
    const event = await readEvent(project, { path: file });
    const { ctx, notifications } = makeContext(project, false);
    const text = `software-writer: the project extension ${target} could not be read: it is not a regular file`;
    const written = captureStderr(t);

    const result = await handler("tool_result")(event, ctx);

    t.mock.restoreAll();
    assert.deepEqual(result, { ...expectedRead(event, text), isError: true });
    assert.deepEqual(written, [`${text}\n`]);
    assert.deepEqual(notifications, []);
  });

  test(`without a UI, /skill:${skill} reports a hidden error with a warning on stderr`, async (t) => {
    const project = makeProject(t, skill, undefined);
    const target = extensionFile(project, skill);
    mkdirSync(target, { recursive: true });
    const { ctx, notifications } = makeContext(project, false);
    const text = `software-writer: the project extension ${target} could not be read: it is not a regular file`;
    const written = captureStderr(t);

    const result = await handler("before_agent_start")(userPromptEvent(prompt), ctx);

    t.mock.restoreAll();
    assert.deepEqual(written, [`${text}\n`]);
    assert.deepEqual(result, hiddenMessage(text));
    assert.deepEqual(notifications, []);
  });

  for (const { content, expected, label } of [
    { content: `${CONTENT}\n\n`, expected: CONTENT, label: "strip both trailing newlines" },
    { content: ` ${CONTENT} \r\n`, expected: ` ${CONTENT} \r`, label: "preserve spaces and carriage returns" },
  ]) {
    test(`both handlers ${label} in the ${skill} extension`, async (t) => {
      const project = makeProject(t, skill, content);
      const event = await readEvent(project, { path: file });
      const text = expectedEnvelope(skill, expected);

      const result = await bothHandlers(project, skill, event);

      assert.deepEqual(result, { notifications: [], prompt: hiddenMessage(text), read: expectedRead(event, text) });
    });
  }

  test(`without a .git boundary, both handlers find the ${skill} extension in an ancestor`, async (t) => {
    const ancestor = makeTemporaryDirectory(t);
    writeExtension(ancestor, skill, CONTENT);
    const cwd = path.join(ancestor, "src", "deep");
    mkdirSync(cwd, { recursive: true });
    const event = await readEvent(cwd, { path: file });

    const result = await bothHandlers(cwd, skill, event);

    assert.deepEqual(result, { notifications: [], prompt: hiddenMessage(envelope), read: expectedRead(event, envelope) });
  });

  test(`without a .git boundary, both handlers ignore a missing ${skill} extension`, async (t) => {
    const cwd = makeTemporaryDirectory(t);
    const blocker = ancestorLookupBlocker(cwd);
    if (blocker !== undefined) {
      t.skip(`the lookup above the temporary directory reaches ${blocker}`);
      return;
    }
    const event = await readEvent(cwd, { path: file });

    const result = await bothHandlers(cwd, skill, event);

    assert.deepEqual(result, { notifications: [], prompt: undefined, read: undefined });
  });

  test(`both handlers silently ignore a missing ${skill} extension from a project subdirectory`, async (t) => {
    const project = makeProject(t, skill, undefined);
    const cwd = path.join(project, "src", "deep");
    mkdirSync(cwd, { recursive: true });
    const event = await readEvent(cwd, { path: file });

    const result = await bothHandlers(cwd, skill, event);

    assert.deepEqual(result, { notifications: [], prompt: undefined, read: undefined });
  });

  for (const { arrange, label, text } of [
    { arrange: undefined, label: "find the project extension from a subdirectory", text: envelope },
    ...ROOTS.map((root) => ({
      arrange: (cwd: string) => { writeFileSync(path.join(cwd, root), ""); },
      label: `search past a regular file named ${root}`,
      text: envelope,
    })),
    {
      arrange: (cwd: string) => { writeExtension(cwd, skill, "Closer rules"); },
      label: "prefer the closest extension file",
      text: expectedEnvelope(skill, "Closer rules"),
    },
  ]) {
    test(`both handlers for ${skill} ${label}`, async (t) => {
      const project = makeProject(t, skill, CONTENT);
      const cwd = path.join(project, "src", "deep");
      mkdirSync(cwd, { recursive: true });
      arrange?.(cwd);
      const event = await readEvent(cwd, { path: file });

      const result = await bothHandlers(cwd, skill, event);

      assert.deepEqual(result, { notifications: [], prompt: hiddenMessage(text), read: expectedRead(event, text) });
    });
  }

  for (const { arrange, label } of [
    { arrange: (cwd: string) => { mkdirSync(path.join(cwd, ".git")); }, label: "a .git directory" },
    { arrange: (cwd: string) => { writeFileSync(path.join(cwd, ".git"), "gitdir: ../.git"); }, label: "a .git file" },
    { arrange: (cwd: string) => { writeExtension(cwd, skill, "\n"); }, label: "a whitespace-only extension" },
  ]) {
    test(`both handlers ignore the ${skill} extension above ${label}`, async (t) => {
      const project = makeProject(t, skill, CONTENT);
      const boundary = path.join(project, "nested");
      const cwd = path.join(boundary, "src");
      mkdirSync(cwd, { recursive: true });
      arrange(boundary);
      const event = await readEvent(cwd, { path: file });

      const result = await bothHandlers(cwd, skill, event);

      assert.deepEqual(result, { notifications: [], prompt: undefined, read: undefined });
    });
  }
}

test("both handlers deliver a writing-code extension file that is a symlink to a regular file", async (t) => {
  const skill = "writing-code";
  const file = skillFile(skill);
  const project = makeProject(t, skill, undefined);
  const target = extensionFile(project, skill);
  mkdirSync(path.dirname(target), { recursive: true });
  const linked = path.join(project, "rules.md");
  writeFileSync(linked, CONTENT);
  symlinkSync(linked, target);
  const event = await readEvent(project, { path: file });
  const text = expectedEnvelope(skill, CONTENT);

  const result = await bothHandlers(project, skill, event);

  assert.deepEqual(result, { notifications: [], prompt: hiddenMessage(text), read: expectedRead(event, text) });
});

test("a read of writing-code/SKILL.md rejects a FIFO extension with a warning without waiting for a writer", async (t) => {
  const skill = "writing-code";
  const file = skillFile(skill);
  const project = makeProject(t, skill, undefined);
  const target = extensionFile(project, skill);
  mkdirSync(path.dirname(target), { recursive: true });
  try {
    // eslint-disable-next-line sonarjs/no-os-command-from-path -- mkfifo lives in a different directory per platform.
    execFileSync("mkfifo", [target], { timeout: 5000 });
  } catch (error) {
    if (error instanceof Error && "code" in error && error.code === "ENOENT") {
      t.skip("mkfifo is not on PATH");
      return;
    }
    throw error;
  }
  const event = await readEvent(project, { path: file });
  const text = `software-writer: the project extension ${target} could not be read: it is not a regular file`;
  // A test timer cannot interrupt a synchronous open that waits for a FIFO writer.
  const script = `
    import { readFileSync } from "node:fs";
    import softwareWriter from "${new URL("../../../plugins/software-writer/pi/index.ts", import.meta.url).href}";
    import { registerOnFakePi } from "${new URL("fake-pi.ts", import.meta.url).href}";
    const { cwd, event } = JSON.parse(readFileSync(0, "utf8"));
    const notifications = [];
    const ui = { notify: (message, level) => notifications.push({ level, message }) };
    const handler = registerOnFakePi(softwareWriter).handlers.get("tool_result");
    const result = await handler(event, { cwd, hasUI: true, ui });
    process.stdout.write(JSON.stringify({ notifications, result }));
  `;

  const output = execFileSync(process.execPath, ["--input-type=module", "--eval", script], {
    encoding: "utf8",
    input: JSON.stringify({ cwd: project, event }),
    timeout: 5000,
  });

  assert.deepEqual(JSON.parse(output), {
    notifications: [{ level: "warning", message: text }],
    result: { ...expectedRead(event, text), isError: true },
  });
});

for (const root of [".pi", ".claude"]) {
  test(`both handlers deliver a writing-code extension from ${root} when it is the only root, without a warning`, async (t) => {
    const skill = "writing-code";
    const project = makeProject(t, skill, undefined);
    writeExtension(project, skill, CONTENT, root);
    const event = await readEvent(project, { path: skillFile(skill) });
    const text = expectedEnvelope(skill, CONTENT);

    const result = await bothHandlers(project, skill, event);

    assert.deepEqual(result, { notifications: [], prompt: hiddenMessage(text), read: expectedRead(event, text) });
  });
}

for (const [chosen, ...others] of [
  [".agents", ".pi"],
  [".pi", ".claude"],
  [".agents", ".claude"],
  [".agents", ".pi", ".claude"],
] as const) {
  test(`both handlers prefer ${chosen} over ${others.join(" and ")} and warn with every directory`, async (t) => {
    const skill = "writing-tests";
    const project = makeProject(t, skill, undefined);
    for (const root of [chosen, ...others]) {
      writeExtension(project, skill, `Rules from ${root}`, root);
    }
    const event = await readEvent(project, { path: skillFile(skill) });
    const text = expectedEnvelope(skill, `Rules from ${chosen}`);
    const warning = {
      level: "warning",
      message: rootsWarning(extensionDirectory(project, chosen), ...others.map((root) => extensionDirectory(project, root))),
    };

    const result = await eachHandler(project, skill, event);

    assert.deepEqual(result, {
      prompt: hiddenMessage(text),
      promptNotifications: [warning],
      read: expectedRead(event, text),
      readNotifications: [warning],
    });
  });
}

test("both handlers warn but deliver nothing when the chosen root lacks the skill's file that a lower root has", async (t) => {
  const skill = "writing-docs";
  const project = makeProject(t, skill, undefined);
  writeExtension(project, "writing-code", CONTENT, ".agents");
  writeExtension(project, skill, CONTENT, ".claude");
  const event = await readEvent(project, { path: skillFile(skill) });
  const warning = {
    level: "warning",
    message: rootsWarning(extensionDirectory(project, ".agents"), extensionDirectory(project, ".claude")),
  };

  const result = await eachHandler(project, skill, event);

  assert.deepEqual(result, { prompt: undefined, promptNotifications: [warning], read: undefined, readNotifications: [warning] });
});

test("both handlers warn but deliver nothing when the chosen root's file holds only whitespace", async (t) => {
  const skill = "writing-docs";
  const project = makeProject(t, skill, undefined);
  writeExtension(project, skill, " \n\t", ".pi");
  writeExtension(project, skill, CONTENT, ".claude");
  const event = await readEvent(project, { path: skillFile(skill) });
  const warning = {
    level: "warning",
    message: rootsWarning(extensionDirectory(project, ".pi"), extensionDirectory(project, ".claude")),
  };

  const result = await eachHandler(project, skill, event);

  assert.deepEqual(result, { prompt: undefined, promptNotifications: [warning], read: undefined, readNotifications: [warning] });
});

test("without a UI, the warning about several roots goes to stderr", async (t) => {
  const skill = "sweeping-dead-code";
  const project = makeProject(t, skill, undefined);
  writeExtension(project, skill, CONTENT, ".pi");
  writeExtension(project, skill, "Rules from .claude", ".claude");
  const event = await readEvent(project, { path: skillFile(skill) });
  const text = expectedEnvelope(skill, CONTENT);
  const warning = rootsWarning(extensionDirectory(project, ".pi"), extensionDirectory(project, ".claude"));
  const { ctx } = makeContext(project, false);
  const promptEvent = userPromptEvent(skillBlockPrompt(skill, skillFile(skill)));
  const written = captureStderr(t);

  const read = await handler("tool_result")(event, ctx);
  const afterRead = [...written];
  const prompt = await handler("before_agent_start")(promptEvent, ctx);

  t.mock.restoreAll();
  assert.deepEqual(afterRead, [`${warning}\n`]);
  assert.deepEqual(written, [`${warning}\n`, `${warning}\n`]);
  assert.deepEqual({ prompt, read }, { prompt: hiddenMessage(text), read: expectedRead(event, text) });
});

test("a nearer extension directory without the skill's file hides the project root's file without a warning", async (t) => {
  const skill = "writing-code";
  const project = makeProject(t, skill, CONTENT);
  const cwd = path.join(project, "packages", "app");
  writeExtension(cwd, "writing-tests", "Rules for the app's tests", ".claude");
  const event = await readEvent(cwd, { path: skillFile(skill) });

  const result = await bothHandlers(cwd, skill, event);

  assert.deepEqual(result, { notifications: [], prompt: undefined, read: undefined });
});

test("a read error under the chosen root follows the warning about several roots", async (t) => {
  const skill = "writing-code";
  const project = makeProject(t, skill, undefined);
  const target = extensionFile(project, skill, ".agents");
  mkdirSync(target, { recursive: true });
  writeExtension(project, skill, CONTENT, ".claude");
  const event = await readEvent(project, { path: skillFile(skill) });
  const { ctx, notifications } = makeContext(project);
  const warning = rootsWarning(extensionDirectory(project, ".agents"), extensionDirectory(project, ".claude"));
  const text = `software-writer: the project extension ${target} could not be read: it is not a regular file`;

  const result = await handler("tool_result")(event, ctx);

  assert.deepEqual(result, { ...expectedRead(event, text), isError: true });
  assert.deepEqual(notifications, [
    { level: "warning", message: warning },
    { level: "warning", message: text },
  ]);
});

test("an empty nearer extension directory hides the project root's file without a warning", async (t) => {
  const skill = "writing-code";
  const project = makeProject(t, skill, CONTENT);
  const cwd = path.join(project, "packages", "app");
  mkdirSync(extensionDirectory(cwd, ".pi"), { recursive: true });
  const event = await readEvent(cwd, { path: skillFile(skill) });

  const result = await bothHandlers(cwd, skill, event);

  assert.deepEqual(result, { notifications: [], prompt: undefined, read: undefined });
});

interface RootState {
  // Builds the state at `.pi`.
  arrange: (project: string) => void;
  // Delivers the `.pi` file when chosen; otherwise fails when found.
  delivers: boolean;
  // Counts as an extension directory.
  found: boolean;
  label: string;
  // A permission change applied after the arrange and undone before cleanup.
  lock?: { mode: number; target: (project: string) => string };
}

const PI_RULES = "Rules from .pi";

const ROOT_STATES: RootState[] = [
  {
    arrange: (project) => {
      writeExtension(project, "writing-code", PI_RULES, ".pi");
    },
    delivers: false,
    found: false,
    label: "`.pi` cannot be searched",
    lock: { mode: 0o000, target: (project) => path.join(project, ".pi") },
  },
  {
    arrange: (project) => {
      symlinkSync("missing", path.join(project, ".pi"));
    },
    delivers: false,
    found: false,
    label: "`.pi` is a symlink to a missing target",
  },
  {
    arrange: (project) => {
      symlinkSync(".pi", path.join(project, ".pi"));
    },
    delivers: false,
    found: false,
    label: "`.pi` is a symlink loop",
  },
  {
    arrange: (project) => {
      writeFileSync(path.join(project, ".pi"), "");
    },
    delivers: false,
    found: false,
    label: "`.pi` is a regular file",
  },
  {
    arrange: (project) => {
      mkdirSync(path.join(project, "shared"));
      symlinkSync("shared", path.join(project, ".pi"));
    },
    delivers: false,
    found: false,
    label: "`.pi` links to a directory without an extension directory",
  },
  {
    arrange: (project) => {
      writeExtension(project, "writing-code", PI_RULES, ".pi");
    },
    delivers: false,
    found: false,
    label: "`.pi/extensions` cannot be searched",
    lock: { mode: 0o000, target: (project) => path.join(project, ".pi", "extensions") },
  },
  {
    arrange: (project) => {
      mkdirSync(path.join(project, ".pi"));
      symlinkSync("missing", path.join(project, ".pi", "extensions"));
    },
    delivers: false,
    found: false,
    label: "`.pi/extensions` is a symlink to a missing target",
  },
  {
    arrange: (project) => {
      mkdirSync(path.join(project, ".pi"));
      symlinkSync("extensions", path.join(project, ".pi", "extensions"));
    },
    delivers: false,
    found: false,
    label: "`.pi/extensions` is a symlink loop",
  },
  {
    arrange: (project) => {
      mkdirSync(path.join(project, ".pi"));
      writeFileSync(path.join(project, ".pi", "extensions"), "");
    },
    delivers: false,
    found: false,
    label: "`.pi/extensions` is a regular file",
  },
  {
    arrange: (project) => {
      mkdirSync(path.join(project, ".pi", "extensions"), { recursive: true });
      symlinkSync("missing", extensionDirectory(project, ".pi"));
    },
    delivers: false,
    found: true,
    label: "its extension directory is a symlink to a missing target",
  },
  {
    arrange: (project) => {
      mkdirSync(path.join(project, ".pi", "extensions"), { recursive: true });
      symlinkSync("software-writer", extensionDirectory(project, ".pi"));
    },
    delivers: false,
    found: true,
    label: "its extension directory is a symlink loop",
  },
  {
    arrange: (project) => {
      mkdirSync(path.join(project, ".pi", "extensions"), { recursive: true });
      // Executable, so only the directory check can reject it.
      writeFileSync(extensionDirectory(project, ".pi"), "", { mode: 0o755 });
    },
    delivers: false,
    found: true,
    label: "its extension directory is an executable regular file",
  },
  {
    arrange: (project) => {
      writeExtension(project, "writing-code", PI_RULES, ".pi");
    },
    delivers: false,
    found: true,
    label: "its extension directory has mode 000",
    lock: { mode: 0o000, target: (project) => extensionDirectory(project, ".pi") },
  },
  {
    arrange: (project) => {
      writeExtension(project, "writing-code", PI_RULES, ".pi");
    },
    delivers: false,
    found: true,
    label: "its extension directory is readable but not searchable",
    lock: { mode: 0o600, target: (project) => extensionDirectory(project, ".pi") },
  },
  {
    arrange: (project) => {
      writeExtension(project, "writing-code", PI_RULES, ".pi");
    },
    delivers: true,
    found: true,
    label: "its extension directory is searchable but not readable",
    lock: { mode: 0o311, target: (project) => extensionDirectory(project, ".pi") },
  },
  {
    arrange: (project) => {
      writeExtension(path.join(project, "shared"), "writing-code", PI_RULES, ".pi");
      mkdirSync(path.join(project, ".pi", "extensions"), { recursive: true });
      symlinkSync(extensionDirectory(path.join(project, "shared"), ".pi"), extensionDirectory(project, ".pi"));
    },
    delivers: true,
    found: true,
    label: "its extension directory is a symlink to a directory",
  },
  {
    arrange: (project) => {
      writeExtension(path.join(project, "shared"), "writing-code", PI_RULES, "");
      symlinkSync("shared", path.join(project, ".pi"));
    },
    delivers: true,
    found: true,
    label: "`.pi` links to a directory with an extension directory",
  },
];

for (const state of ROOT_STATES) {
  test(`when ${state.label} and .claude has the file, both handlers follow the rule for the chosen root`, { skip: state.lock !== undefined && isRoot }, async (t) => {
    const skill = "writing-code";
    const project = makeProject(t, skill, undefined);
    writeExtension(project, skill, CONTENT, ".claude");
    const pi = extensionDirectory(project, ".pi");
    const warning = { level: "warning", message: rootsWarning(pi, extensionDirectory(project, ".claude")) };
    const event = await readEvent(project, { path: skillFile(skill) });
    state.arrange(project);
    const locked = state.lock === undefined ? undefined : state.lock.target(project);
    if (locked !== undefined && state.lock !== undefined) {
      chmodSync(locked, state.lock.mode);
    }
    try {
      if (!state.found) {
        const text = expectedEnvelope(skill, CONTENT);

        const result = await bothHandlers(project, skill, event);

        assert.deepEqual(result, { notifications: [], prompt: hiddenMessage(text), read: expectedRead(event, text) });
      } else if (state.delivers) {
        const text = expectedEnvelope(skill, PI_RULES);

        const result = await eachHandler(project, skill, event);

        assert.deepEqual(result, {
          prompt: hiddenMessage(text),
          promptNotifications: [warning],
          read: expectedRead(event, text),
          readNotifications: [warning],
        });
      } else {
        const { ctx, notifications } = makeContext(project);
        const text = `software-writer: the project extension ${pi} could not be read: it is not a searchable directory`;

        const result = await handler("tool_result")(event, ctx);

        assert.deepEqual(result, { ...expectedRead(event, text), isError: true });
        assert.deepEqual(notifications, [warning, { level: "warning", message: text }]);
      }
    } finally {
      if (locked !== undefined) {
        chmodSync(locked, 0o700);
      }
    }
  });

  test(`when ${state.label} under a lower root, both handlers deliver from .agents`, { skip: state.lock !== undefined && isRoot }, async (t) => {
    const skill = "writing-code";
    const project = makeProject(t, skill, undefined);
    writeExtension(project, skill, CONTENT, ".agents");
    const warnings = state.found
      ? [{ level: "warning", message: rootsWarning(extensionDirectory(project), extensionDirectory(project, ".pi")) }]
      : [];
    const text = expectedEnvelope(skill, CONTENT);
    const event = await readEvent(project, { path: skillFile(skill) });
    state.arrange(project);
    const locked = state.lock === undefined ? undefined : state.lock.target(project);
    if (locked !== undefined && state.lock !== undefined) {
      chmodSync(locked, state.lock.mode);
    }
    try {
      const result = await eachHandler(project, skill, event);

      assert.deepEqual(result, {
        prompt: hiddenMessage(text),
        promptNotifications: warnings,
        read: expectedRead(event, text),
        readNotifications: warnings,
      });
    } finally {
      if (locked !== undefined) {
        chmodSync(locked, 0o700);
      }
    }
  });
}
