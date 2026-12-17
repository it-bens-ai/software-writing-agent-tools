# Software Writer

Four universal, opinionated skills for writing software: `writing-code`, `writing-tests`, `writing-docs`, and `sweeping-dead-code`. Each ships a workflow with universal rules and an extension contract through which projects register their own conventions. `writing-code` carries one reference per language (Bash, Go, Python, TypeScript, PHP), naming the language's documentation sources and doc-comment convention. `writing-tests` carries one per **test framework**, holding its table construct. `sweeping-dead-code` carries one tool reference per language, holding the definition-search commands and the read-only invocation of each dead-code tool.

The skills are opinionated by design. Opinions can be tuned within the extension contract; a project that disagrees beyond that should copy the plugin and go its own way.

## Quick Start

```bash
/plugin marketplace add it-bens-ai/software-writing-agent-tools
/plugin install software-writer@software-writing-agent-tools
```

**Restart Claude Code** after installing or updating so the extension-delivery hooks load.

Without project-specific additions, the skills run on universal defaults: stack detection from file extensions and project signals, the universal test-data source list, the built-in documentation-surface taxonomy, and a `CLAUDE.md` pointer-file convention.

## Skills

### Writing Code

**Triggers:** writing or editing implementation code — any change that adds, modifies, or removes logic, signatures, or comments on the lines being written, including cleaning up the comments on code being edited. Test files and their fixtures belong to `writing-tests`, except deleting a test whose only subject a `writing-code` edit deleted.

**Behavior:** consults the documentation source the stack reference lists before any uncertain API call, gates new package dependencies on an existence check, routes wrapped domains through in-repo primitives, refuses unrecognized or invalid input with a message before any fallback runs (logging then falling back only where the fallback is documented), validates arguments before the first side effect, deletes a dead guard only after tracing its inputs through every caller (keeping one that type narrowing or argument validation needs and reporting one whose reachability stays unresolved), calls an existing helper instead of writing a second copy of a function or a second definition of a rule, list, or value that has to change together with an existing one, holds every place where a new failure is now swallowed, on each call path, to that same fallback rule, enforces explicit dependency entry and a non-test caller for every new export, parameter, option, default, overload, and accepted type (a dependency drops a test-only default and is passed from the composition root; a published surface is reported instead), deletes symbols an edit leaves without a non-test reference other than a write (searching the stack's indirect-reference forms, repeating until nothing more is orphaned), scans each line against the footguns the project registers in `code.footgun_additions`, and checks every comment written, edited, or kept on those lines against the code it describes, except existing comments matching `comments.preserve_patterns`. It runs any claim a comment makes about the language, interpreter, or tool in an isolated probe (a run corrects only the part it refutes, and a claim that cannot be run here stays and is reported as unverified), then classifies the comment into a two-tier policy (API doc comments as contract, implementation comments as point-of-use why).

### Writing Tests

**Triggers:** authoring, editing, deleting, or reviewing automated tests, individual cases, or their fixtures.

**Behavior:** traces each subject to production callers, declared entry points, and test-side references; applies a project's `tests.skip_subjects` policy only to routine authoring, reports the policy and uncovered behavior, and lets an explicit request override it without removing the remaining checks. It stops and reports to the caller when the subject has no production caller, the arrange needs a state no caller produces, or removing the code under test changes no output on any input. It takes the classicist position (state verification through the public API, real collaborators, test doubles only at genuine boundaries), adds a production seam only when production independently needs it, sources arrange data so the test is self-explanatory, structures bodies as AAA or the framework's table construct, uses the installed PHPUnit version to select its data-provider binding, guards order/parallel independence, and applies reason-dependent checks before deleting a case. The final gate covers case redundancy, guard-clause isolation, falsifiability (the test fails when the behavior is removed, and a realistic change can make it fail), and every reachable guard, refusal, option, default, and blocking rule the edit adds or changes.

### Writing Docs

**Triggers:** writing or editing a repository documentation surface — a README, an architecture document, a `CLAUDE.md`/`AGENTS.md` pointer file, or a registered project surface. Code comments, commit messages, and PR descriptions are out of scope.

**Behavior:** applies fixed surface shapes, including the Handled / Refused / Not covered contract and the existence gate for pointer files. Each fact has one owner unless the project exempts a surface; other surfaces point to it. The skill applies style rules while writing.

Step 4 checks edited prose against `references/anti-slop-check.md` and skips pointer files. The agent runs the check in a fresh subagent if it can start one, inline otherwise. The final check covers ownership, cross-references, and agreement with the code.

### Sweeping Dead Code

**Triggers:** an explicit request to find, list, audit, or sweep unused or dead code across a path, the repository, or a branch. It does not activate during implementation work. Code an edit orphans belongs to `writing-code`.

**Behavior:** reports only and never edits, deletes, stages, or formats a project file. It asks for the scope when the request names none, enumerates every definition in scope with the stack's search commands into a JSON Lines ledger in the system temporary directory, and runs the dead-code tools the project already has (knip, staticcheck, deadcode, vulture, pylint, the shipmonk PHPStan extension, Psalm, ShellCheck) in the read-only form its tool reference gives, or as a `sweep.tools` command the user approved, stopping the sweep when a tool run changes a tracked or unignored file. It collects plain-name, indirect-reference, and non-code evidence per row, traces production reachability from published surfaces, executable entries, and configured entry points, traverses test roots independently, and classifies each row `published`, `live`, `uncertain`, `test-only`, or `dead`. Every `dead` and `test-only` row goes through a refutation before the report lists it. Fresh subagents run it in batches of `sweep.refutation_batch_size` rows and get the rows without the evidence collected for them. When the host cannot start subagents, the refutation runs in the session, and the report marks those rows "refutation not independent".

**Model:** none of the four skills pins a model or effort level, so they run on whatever model the session uses. `sweeping-dead-code` spawns its refutation subagents on the session's model and pins none.

## Extension Contract

Projects can add instructions at `Pre-Step-N` and `Post-Step-N` or override named values with project conventions. Extensions can cite project documentation that the skills read on demand. Without an extension, each skill uses its defaults.

Extension files live at `.claude/extensions/software-writer/<skill>.md`. On Claude Code, the plugin's own hooks deliver them wrapped in a structural envelope whenever the matching skill runs, so projects carry no delivery configuration. On pi, the npm package's extension delivers the same files.

`EXTENSION.md` owns the contract: extension file layout, delivery, both mechanisms in detail, reference-like extensions, the recognized named values per skill, and worked examples for registering a code framework and extending the documentation surface map.

The companion plugin `software-writer-extension-setup` writes extension files for you. Its `setting-up-software-writer-extension` skill explores the codebase, drafts each extension with you, and updates existing files when the codebase changes. On Codex it also maintains the root `AGENTS.override.md`.

## Pi

The npm package `@it-bens-ai/software-writing-agent-tools` includes the four skills and the pi extension in `pi/index.ts`.

### Supported versions

Use pi 1.5.1 or newer with Node.js 22.19 or newer.

### Extension delivery

The extension looks for `.claude/extensions/software-writer/<skill>.md` in pi's working directory, then in each parent up to and including the git root (the first directory that contains `.git`), or up to the filesystem root when no directory does. It uses the first matching path.

For each of this plugin's four skills, the extension checks where the model starts reading `skills/<skill>/SKILL.md`. It appends the `<project_extension>` envelope to the result only when the read starts at the first line. On `/skill:<name>`, the model receives the envelope as a hidden message after the expanded skill.

A missing or whitespace-only file adds nothing. If the path exists but isn't a readable regular file, pi warns you and names the path, in its interface or, without one, on stderr. The read returns an error naming the path. On `/skill:<name>`, the hidden message contains the warning instead.

See `EXTENSION.md` §Delivery for the envelope format.

### Known gaps

- If you enter `/skill:<name>` while the agent is working, pi queues the command. That run gets no extension. Send the command when the agent is idle.
- If you install the package with `pi install -l`, pi loads it only after you trust the project.
- A user or project skill with the same name as one of the four skills takes precedence. That skill gets no extension.
- If the path to the package's skill directory contains a double quote (`"`), `/skill:<name>` gets no extension, because the extension, like pi's own skill-block parser, cannot read that location. A read of the skill's `SKILL.md` still gets it.

## House Style

The opinions the skills own, with their honest status:

| Opinion | Status |
|---|---|
| Classicist testing stance; production seams over mocks | Backed by change-detector literature and recent over-mocking evidence; still a stance — the mockist school exists. |
| Default no implementation comment; API doc comments are the contract | A two-tier synthesis of the two major comment-philosophy positions, which disagree on exactly this point. |
| Every fact has one owning surface | Aligned with the docs-DRY "define once" principle; stricter than ARID; per-surface exemptions supported via `docs.surfaces`. |
| Pointer file ≤30 lines, pointer-only, existence-gated | House style for context economy; the public AGENTS.md convention sets no ceiling and trends verbose. |
| Sentence-length targets | House numbers; near, not identical to, industry consensus. |
| No symbol without a non-test caller: every new export, parameter, option, default, overload and accepted type needs one, symbols an edit orphans are deleted | Speculative Generality diagnostic plus YAGNI, sharpened by Hyrum's Law; the orphan rule is the same diagnostic applied to removals. |

## License

MIT
