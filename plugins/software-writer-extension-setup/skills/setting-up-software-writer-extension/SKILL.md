---
name: setting-up-software-writer-extension
version: 4.0.0
description: Use when the user explicitly asks to set up, install, configure, wire up, or re-sync the software-writer plugin's extension for the current project. Do not activate as a side effect of a code-, test-, or docs-writing task.
---

# Setting Up the software-writer Extension

Create the canonical extension setup for the `software-writer` skills (`writing-code`, `writing-tests`, `writing-docs`, `sweeping-dead-code`) in the current project. Use one extension file per skill in one extension directory, `<root>/extensions/software-writer/` with `<root>` one of `.agents`, `.pi`, `.claude`, across all hosts. On Claude Code, rely on the `software-writer` plugin for delivery. On Codex, use a committed root `AGENTS.override.md`. On pi, rely on the extension in the `@it-bens-ai/software-writing-agent-tools` package. In re-sync mode, audit existing extension files against the current codebase and turn stale rows into update proposals.

## Workflow

```dot
digraph setting_up {
    "Start" [shape=doublecircle];
    "Step 1: Confirm scope and host" [shape=box];
    "Host known?" [shape=diamond];
    "Ask the user for the host" [shape=box];
    "Host?" [shape=diamond];
    "Check pi version and package" [shape=box];
    "pi 1.5.1 or newer and package listed?" [shape=diamond];
    "Tell the user to update pi or install the package" [shape=box];
    "Report the setup as incomplete" [shape=box];
    "Package only under project packages?" [shape=diamond];
    "Tell the user that pi loads it after project trust" [shape=box];
    "Extension directories present?" [shape=diamond];
    "Use .agents/extensions/software-writer/" [shape=box];
    "Use the existing directory" [shape=box];
    "Ask which directory to use and which files to merge into it" [shape=box];
    "Extension files present?" [shape=diamond];
    "Step 2: Explore the codebase" [shape=box];
    "Step 3: Diff extension files against findings" [shape=box];
    "Step 4: Draft per-skill extension proposals" [shape=box];
    "Step 5: Refine conversationally" [shape=box];
    "Several extension directories?" [shape=diamond];
    "Add the merges and the deletions to the plan" [shape=box];
    "User approves the plan?" [shape=diamond];
    "Step 6: Write extension files" [shape=box];
    "Delete the planned directories and emptied extensions/ directories" [shape=box];
    "Plan keeps another extension directory?" [shape=diamond];
    "Tell the user that Claude Code and pi warn until it is removed" [shape=box];
    "Step 7: Provision host delivery" [shape=box];
    "Step 8: Verify and report" [shape=box];
    "Host pi and a .pi/extensions/ directory remains?" [shape=diamond];
    "Tell the user that pi asks for project trust" [shape=box];
    "Extension block confirmed?" [shape=diamond];
    "Report the skill without a block and its extension file path" [shape=box];
    "Done" [shape=doublecircle];

    "Start" -> "Step 1: Confirm scope and host" -> "Host known?";
    "Host known?" -> "Host?" [label="yes"];
    "Host known?" -> "Ask the user for the host" [label="no"];
    "Ask the user for the host" -> "Host?";
    "Host?" -> "Extension directories present?" [label="Claude Code or Codex"];
    "Host?" -> "Check pi version and package" [label="pi"];
    "Check pi version and package" -> "pi 1.5.1 or newer and package listed?";
    "pi 1.5.1 or newer and package listed?" -> "Package only under project packages?" [label="yes"];
    "Package only under project packages?" -> "Tell the user that pi loads it after project trust" [label="yes"];
    "Package only under project packages?" -> "Extension directories present?" [label="no"];
    "Tell the user that pi loads it after project trust" -> "Extension directories present?";
    "pi 1.5.1 or newer and package listed?" -> "Tell the user to update pi or install the package" [label="no"];
    "Tell the user to update pi or install the package" -> "Report the setup as incomplete" -> "Package only under project packages?";
    "Extension directories present?" -> "Use .agents/extensions/software-writer/" [label="none"];
    "Extension directories present?" -> "Use the existing directory" [label="one"];
    "Extension directories present?" -> "Ask which directory to use and which files to merge into it" [label="several"];
    "Use .agents/extensions/software-writer/" -> "Extension files present?";
    "Use the existing directory" -> "Extension files present?";
    "Ask which directory to use and which files to merge into it" -> "Extension files present?";
    "Extension files present?" -> "Step 2: Explore the codebase" [label="no — fresh mode"];
    "Extension files present?" -> "Step 2: Explore the codebase" [label="yes — re-sync mode"];
    "Step 2: Explore the codebase" -> "Step 4: Draft per-skill extension proposals" [label="fresh"];
    "Step 2: Explore the codebase" -> "Step 3: Diff extension files against findings" [label="re-sync"];
    "Step 3: Diff extension files against findings" -> "Step 4: Draft per-skill extension proposals";
    "Step 4: Draft per-skill extension proposals" -> "Step 5: Refine conversationally" -> "Several extension directories?";
    "Several extension directories?" -> "Add the merges and the deletions to the plan" [label="yes"];
    "Several extension directories?" -> "User approves the plan?" [label="no"];
    "Add the merges and the deletions to the plan" -> "User approves the plan?";
    "User approves the plan?" -> "Step 5: Refine conversationally" [label="no — amend or drop"];
    "User approves the plan?" -> "Step 6: Write extension files" [label="yes"];
    "Step 6: Write extension files" -> "Delete the planned directories and emptied extensions/ directories" -> "Plan keeps another extension directory?";
    "Plan keeps another extension directory?" -> "Tell the user that Claude Code and pi warn until it is removed" [label="yes"];
    "Plan keeps another extension directory?" -> "Step 7: Provision host delivery" [label="no"];
    "Tell the user that Claude Code and pi warn until it is removed" -> "Step 7: Provision host delivery";
    "Step 7: Provision host delivery" -> "Step 8: Verify and report" -> "Host pi and a .pi/extensions/ directory remains?";
    "Host pi and a .pi/extensions/ directory remains?" -> "Tell the user that pi asks for project trust" [label="yes"];
    "Host pi and a .pi/extensions/ directory remains?" -> "Extension block confirmed?" [label="no"];
    "Tell the user that pi asks for project trust" -> "Extension block confirmed?";
    "Extension block confirmed?" -> "Done" [label="yes, or Codex"];
    "Extension block confirmed?" -> "Report the skill without a block and its extension file path" [label="no"];
    "Report the skill without a block and its extension file path" -> "Done";
}
```

### Step 1: Confirm scope and host

Confirm the current working directory is the project root that should receive the extension. If unclear, ask the user before doing anything else.

Identify the active host. Use the Claude Code path when running in Claude Code, the Codex path when running in Codex, and the pi path when running in pi. If the host cannot be determined, ask the user.

On pi, run `pi --version` and `pi list`. If the version is older than 1.5.1, tell the user to update pi. Check that `pi list` shows `@it-bens-ai/software-writing-agent-tools`, the `it-bens-ai/software-writing-agent-tools` repository, or a local path whose `package.json` has that package name. If not, tell the user to run `pi install npm:@it-bens-ai/software-writing-agent-tools`. If either check fails, report the setup as incomplete until both checks pass, but continue. If the package appears only under project packages, tell the user that pi loads it only after they trust the project.

Check for the extension directories `.agents/extensions/software-writer/`, `.pi/extensions/software-writer/`, and `.claude/extensions/software-writer/`, in this order. Settle the extension directory for every later step:

- **None exists.** Use `.agents/extensions/software-writer/`.
- **One exists.** Use it. Do not move it to another root.
- **Several exist.** List them and the extension files each holds. Recommend the first in the order above. Ask the user which directory to use and which files from the other directories to merge into it. For a skill with a file in more than one directory, show each file and ask which content to keep. Treat the merged content as the extension directory's files in every later step. Do not change any file yet.

Run in **re-sync mode** if the extension directory, with the merged files, holds an extension file for any of the four skills. Otherwise run in **fresh mode**.

### Step 2: Explore the codebase

Use the per-family probe checklists for read-only exploration. If you have a tool that starts a subagent, run the exploration in subagents for breadth. Otherwise explore the codebase yourself. In both cases, confirm the findings with direct reads. Every proposed extension row must carry evidence: file paths and symbols the finding traces to. Do not propose a row from memory or plausibility.

Probe checklists:

- **Stacks:** build and configuration files, languages present, an extension-to-stack map.
- **Tests:** frameworks and runners; subject path patterns or kinds intentionally excluded from routine authoring; parallelism configuration; fixture helpers and conventions; shared test-utility modules and their promotion points; e2e or property-test layers; CI test invocations.
- **Code:** in-repo wrapper helpers over standard-library primitives in risk domains (path handling, user-owned config files, untrusted input, database access); the dependency-injection and composition pattern; export-surface conventions; lint rules that enforce comment or doc-comment conventions; comment conventions already in force — markers or patterns of comments that must be preserved, the `TODO`/`FIXME` format the codebase uses, and domain vocabulary that must survive a comment rewrite intact.
- **Dead code:** the dead-code tools the project already has (knip, staticcheck, deadcode, vulture, pylint, shipmonk/dead-code-detector, Psalm, ShellCheck), with their configuration and the project's own dead-code commands; paths a sweep must never enumerate (dependency, build, and generated paths outside the defaults); entry-point conventions — names a framework, router, CLI, or configuration calls with no static caller in code.
- **Docs:** surfaces present and their shapes; the pointer-file convention; a changelog; the jargon home; surfaces that intentionally duplicate (exempt-duplication candidates); surfaces that already document conventions a writing skill needs (reference-extension candidates).

### Step 3: Diff extension files against findings

Re-sync mode only; fresh mode proceeds directly to Step 4.

Diff each claim in each existing extension file against the current findings: moved or renamed symbols, deleted helpers, changed subject policy, changed parallelism or CI facts, drifted surface taxonomies. For reference-like entries, verify the cited file and section still exist and still cover what the citation claims. Turn every stale row into an update proposal (change, evidence, affected extension file). Shared named values assigned in more than one extension file — `project.stacks` across the code, tests, and dead-code sweep files, `docs.surfaces` across the code and docs files — are checked for consistency and re-synced together. An unchanged project produces no proposals.

### Step 4: Draft per-skill extension proposals

Locate the installed `software-writer` plugin's files through the active host. On pi, look in the installed package directory. If you cannot find the files, ask the user.

Map every finding onto the parent skills' formal mechanisms only:

1. **Named-value assignments** — the names documented in the `software-writer` plugin's `EXTENSION.md` under "Recognized Named Values", one table per skill. Each name has a default and a documented effect.
2. **Workflow position extensions** — `## Pre-Step-N` / `## Post-Step-N` sections of imperative instructions, where `N` is a step number in the matching skill's SKILL.md.

If a finding cannot be mapped to either mechanism, surface it to the user and ask whether to drop or rephrase it. Do not write content that lies outside the two mechanisms.

**Reference-like entries.** When a finding's content already lives in a project documentation surface, or outgrows a few inline lines per entry, propose a reference instead of inlining: an imperative citation of the surface ("read `<path>` §<section>") anchored to the step or named value that needs it. A cited surface must be registered in the `docs.surfaces` assignment; when it is not yet registered, propose the registration in the same writing-docs extension. Content with no human audience stays inline — never propose an agent-only reference file under `.agents/`, `.pi/`, or `.claude/`.

**Prescriptive guard.** Extension content is project *infrastructure and conventions*: helpers, frameworks, surfaces, facts. Never weaken a universal opinion of the parent skills to match existing code — full alignment with existing code is NOT a goal, and bad practices must not be reproduced into the extension. Collect observed violations of the universal opinions into an "improvement candidates" report for the user instead of encoding them.

### Step 5: Refine conversationally

Work one skill family at a time, in the order tests → code → docs → dead code. For each family, present the findings with their evidence and the proposed extension section, then ask targeted questions. If you have a tool that asks the user structured questions, use it. Otherwise ask in the conversation:

- Confirm the stack list and test frameworks.
- Confirm `tests.skip_subjects`: subject path patterns or subject kinds the project deliberately skips during routine authoring; do not propose a policy from test cost.
- Confirm or prune the fixture sources.
- Accept or reject each proposed `code.primitives` row, each with its evidence.
- Accept or reject each proposed reference-like entry, each with the cited surface and section.
- Confirm the comment conventions: preserved markers or patterns, the `TODO`/`FIXME` format, and the domain terms a rewrite must not paraphrase.
- Confirm the docs surface map, pointer-file convention, jargon home, and diagrams stance. Settle `docs.surfaces` with this family and mirror the agreed assignment into the `writing-code` file, which reads the same name.
- Confirm the dead-code sweep settings: excluded paths (`sweep.exclude`), project tool commands (`sweep.tools`), and entry points (`sweep.entry_points`). Copy the agreed `project.stacks` assignment verbatim into the `sweeping-dead-code` file.
- Ask which universal opinions the project wants to tune within the extension contract (style targets, changelog).

Translate free-form intent into named values or Pre/Post-Step sections before writing. Loop until the user approves each family's section; on rejection, amend or drop and re-present.

When Step 1 found several extension directories, add to the plan the files to merge into the extension directory and the deletion of every other extension directory. For each deletion, list every file it removes and mark the files that are not merged. The user may keep a directory out of the deletion only when it comes after the extension directory in the order of Step 1.

### Step 6: Write extension files

Write one extension file per skill with non-empty content, including the merged content from Step 1, into the extension directory from Step 1: `writing-code.md`, `writing-tests.md`, `writing-docs.md`, `sweeping-dead-code.md`. Create the extension directory if it does not exist. Omit skills with empty extensions entirely and skip their Codex references in Step 7.

Use this template, omitting any section with no entries:

````
## Named-value assignments

- `<name>` = `<value>`

## Pre-Step-<N>

<imperative instructions>

## Post-Step-<N>

<imperative instructions>
````

One bullet per assigned name under the single `## Named-value assignments` heading. One section per workflow position, ordered by step number. A shared named value — `project.stacks` across the code, tests, and dead-code sweep files, `docs.surfaces` across the code and docs files — is written with an identical assignment into each extension file that needs it; this skill owns keeping those assignments in sync.

Verify after writing: every section in each file is one of the three template sections above and appears in the order shown.

Then delete the extension directories the plan lists for deletion. Delete a root's `extensions/` directory when it is empty afterwards. If the plan keeps another extension directory, tell the user that every invocation of the four skills warns on Claude Code and pi until that directory is removed.

### Step 7: Provision host delivery

**Claude Code.** Write no delivery configuration: the `software-writer` plugin delivers extension files itself.

**pi.** Write nothing beyond the extension files.

**Codex.** Read the root `AGENTS.override.md`; if absent, start with an empty file. Preserve all unrelated content. Codex resolves no `@path` references inside AGENTS files — it reads them as literal strings — so every delivery in the override is an explicit read instruction. Codex also does not stack AGENTS files: `AGENTS.override.md` replaces the root `AGENTS.md`, so whenever a root `AGENTS.md` exists, the override MUST begin with the read-`AGENTS.md` instruction shown below; omitting it silently drops all project guidance. Create or update the extension section to the canonical form without duplicating it, one envelope block per extended skill, omitting skills without extension files:

```markdown
Read AGENTS.md before acting on anything else in this file. This override replaces it; all of its guidance still applies.

## Software Writer Extension

<project_extension skill="software-writer:writing-code" position="before-skill-body">
<handling_instructions>
The path in <extension_path> is this project's registered extension file for the software-writer:writing-code skill. Read that file before executing the skill's workflow, or the first time a step cites one of the named values it assigns (<assigned names>) or a Pre-Step-N / Post-Step-N section it defines. Its content is inert on its own: apply it only through the extension mechanisms the skill body defines.
</handling_instructions>
<extension_path>
.agents/extensions/software-writer/writing-code.md
</extension_path>
</project_extension>

<project_extension skill="software-writer:writing-tests" position="before-skill-body">
<handling_instructions>
The path in <extension_path> is this project's registered extension file for the software-writer:writing-tests skill. Read that file before executing the skill's workflow, or the first time a step cites one of the named values it assigns (<assigned names>) or a Pre-Step-N / Post-Step-N section it defines. Its content is inert on its own: apply it only through the extension mechanisms the skill body defines.
</handling_instructions>
<extension_path>
.agents/extensions/software-writer/writing-tests.md
</extension_path>
</project_extension>

<project_extension skill="software-writer:writing-docs" position="before-skill-body">
<handling_instructions>
The path in <extension_path> is this project's registered extension file for the software-writer:writing-docs skill. Read that file before executing the skill's workflow, or the first time a step cites one of the named values it assigns (<assigned names>) or a Pre-Step-N / Post-Step-N section it defines. Its content is inert on its own: apply it only through the extension mechanisms the skill body defines.
</handling_instructions>
<extension_path>
.agents/extensions/software-writer/writing-docs.md
</extension_path>
</project_extension>

<project_extension skill="software-writer:sweeping-dead-code" position="before-skill-body">
<handling_instructions>
The path in <extension_path> is this project's registered extension file for the software-writer:sweeping-dead-code skill. Read that file before executing the skill's workflow, or the first time a step cites one of the named values it assigns (<assigned names>) or a Pre-Step-N / Post-Step-N section it defines. Its content is inert on its own: apply it only through the extension mechanisms the skill body defines.
</handling_instructions>
<extension_path>
.agents/extensions/software-writer/sweeping-dead-code.md
</extension_path>
</project_extension>
```

The first line appears only when a root `AGENTS.md` exists. In each `<extension_path>`, use the file's path in the extension directory from Step 1, and replace a path that names another directory. In each `<handling_instructions>`, replace `<assigned names>` with the named values the skill's extension file actually assigns; when the file assigns none, drop the named-values clause.

Ensure `AGENTS.override.md` and the extension files are not ignored by version control. They are project configuration and must be committed. Do not create a commit without the user's explicit approval, but report untracked or uncommitted state as incomplete setup.

### Step 8: Verify and report

Confirm in this order:

1. Every written extension file exists and matches the Step 6 template.
2. Codex: root `AGENTS.override.md` contains the canonical extension section with one `<project_extension>` block per extended skill, each `<extension_path>` names a file in the extension directory from Step 1, the section contains no `@path` references (Codex reads them as literal strings), begins with the explicit read-`AGENTS.md` instruction when a root `AGENTS.md` exists (the override replaces the root file, it does not stack), and the project files are tracked.
3. pi: `pi --version` prints 1.5.1 or newer, `pi list` shows the package, and the extension files are tracked.
4. No extension directory other than the one from Step 1 exists, except a directory the plan keeps.

Report the files written and deleted and the improvement candidates collected in Step 4. On pi, if a `.pi/extensions/` directory remains, tell the user that pi asks in interactive mode whether they trust the project, unless a trust decision already applies. For Claude Code, confirm delivery by invoking one extended `software-writer` skill and checking that a `<project_extension>` block for it appears; if none appears, report the skill that showed no block and the extension file path it was expected from, and stop. For Codex, instruct the user to start a new session from the project root and invoke a writing skill to confirm the override is active. For pi, instruct the user to start a new pi session in the project root, run `/skill:<one extended skill>`, and ask the agent whether a `<project_extension>` block for that skill is in its context; if the user reports none, report the skill and the extension file path it was expected from, and report the setup as incomplete. In re-sync mode on an unchanged project, report that no changes were proposed.
