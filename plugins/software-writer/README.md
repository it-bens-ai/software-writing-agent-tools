# Software Writer

## Purpose

Universal, opinionated skills for writing software: `writing-code`, `writing-tests`, `writing-docs`, and `sweeping-dead-code`. Each ships a workflow with universal rules. Projects register their own conventions through the extension contract in [`EXTENSION.md`](./EXTENSION.md).

The skills are opinionated by design. [`EXTENSION.md`](./EXTENSION.md) describes how far a project can tune them.

### House style

The opinions the skills own, with their honest status:

| Opinion | Status |
|---|---|
| Classicist testing stance; production seams over mocks | Backed by change-detector literature and recent over-mocking evidence. Still a stance, because the mockist school exists. |
| Default no implementation comment; API doc comments are the contract | A two-tier synthesis of the two major comment-philosophy positions, which disagree on exactly this point. |
| Every fact has one owning surface | Aligned with the docs-DRY "define once" principle; stricter than ARID; per-surface exemptions supported via `docs.surfaces`. |
| Pointer file ≤30 lines, pointer-only, existence-gated | House style for context economy. The public AGENTS.md convention sets no ceiling and trends verbose. |
| Sentence-length targets | House numbers; near, not identical to, industry consensus. |
| No symbol without a non-test caller: every new export, parameter, option, default, overload and accepted type needs one, symbols an edit orphans are deleted | Speculative Generality diagnostic plus YAGNI, sharpened by Hyrum's Law. The orphan rule is the same diagnostic applied to removals. |

## Public API

The public API is the four skills and the extension contract. The plugin defines no commands, agents, or MCP servers. [Install](../../README.md#install) and [Usage](../../README.md#usage) in the root README cover installation and the first run.

Without an extension file, the skills run on universal defaults. These include stack detection from file extensions and project signals, the universal test-data source list, the built-in documentation-surface taxonomy, and a `CLAUDE.md` pointer-file convention.

`EXTENSION.md` owns the extension contract: the extension file layout, delivery per host, both mechanisms, reference-like extensions, and the recognized named values per skill. The companion plugin `software-writer-extension-setup` writes extension files for you.

### Writing Code

Triggers: writing or editing implementation code. It covers any change that adds, modifies, or removes logic, signatures, or comments on the lines being written. That includes cleaning up the comments on code being edited. Test files and their fixtures belong to `writing-tests`, except deleting a test whose only subject a `writing-code` edit deleted.

`writing-code` carries one reference per language (Bash, Go, Python, TypeScript, PHP). Each names the language's documentation sources and doc-comment convention. The skill:

- consults the documentation source the stack reference lists before any uncertain API call
- gates new package dependencies on an existence check
- routes wrapped domains through in-repo primitives
- refuses unrecognized or invalid input with a message before any fallback runs, and logs then falls back only where the fallback is documented
- validates arguments before the first side effect
- deletes a dead guard only after tracing its inputs through every caller. It keeps a guard that type narrowing or argument validation needs, and reports one whose reachability stays unresolved.
- calls an existing helper instead of writing a second copy of a function
- reuses an existing rule, list, or value instead of writing a second definition that has to change together with it
- holds every place where a new failure is now swallowed, on each call path, to that same fallback rule
- enforces explicit dependency entry and a non-test caller for every new export, parameter, option, default, overload, and accepted type. A dependency drops a test-only default and is passed from the composition root. A published surface is reported instead.
- deletes symbols an edit leaves without a non-test reference other than a write. It searches the stack's indirect-reference forms and repeats until nothing more is orphaned.
- scans each line against the footguns the project registers in `code.footgun_additions`
- checks every comment written, edited, or kept on those lines against the code it describes, except existing comments matching `comments.preserve_patterns`

The skill runs any claim a comment makes about the language, interpreter, or tool in an isolated probe. A run corrects only the part it refutes. A claim that cannot be run here stays and is reported as unverified. The skill then classifies the comment into a two-tier policy: API doc comments as contract, implementation comments as point-of-use why.

### Writing Tests

Triggers: authoring, editing, deleting, or reviewing automated tests, individual cases, or their fixtures.

`writing-tests` carries one reference per test framework, holding its table construct. The skill:

- traces each subject to production callers, declared entry points, and test-side references
- applies a project's `tests.skip_subjects` policy only to routine authoring and reports the policy and uncovered behavior. An explicit request overrides the policy without removing the remaining checks.
- stops and reports to the caller when the subject has no production caller or the arrange needs a state no caller produces
- also stops and reports when removing the code under test changes no output on any input
- takes the classicist position: state verification through the public API, real collaborators, and test doubles only at genuine boundaries
- adds a production seam only when production independently needs it
- sources arrange data so the test is self-explanatory
- structures bodies as AAA or the framework's table construct
- uses the installed PHPUnit version to select its data-provider binding
- guards order and parallel independence
- applies reason-dependent checks before deleting a case

The final gate covers case redundancy, guard-clause isolation, and falsifiability. A falsifiable test fails when the behavior is removed, and a realistic change can make it fail. The gate also covers every reachable guard, refusal, option, default, and blocking rule the edit adds or changes.

### Writing Docs

Triggers: writing or editing a repository documentation surface, such as a README, an architecture document, a `CLAUDE.md`/`AGENTS.md` pointer file, or a registered project surface. Code comments, commit messages, and PR descriptions are out of scope.

The skill applies fixed surface shapes, including the Handled / Refused / Not covered contract and the existence gate for pointer files. Each fact has one owner unless the project exempts a surface. Other surfaces point to it. The skill applies style rules while writing.

Step 4 checks edited prose against `references/anti-slop-check.md` and skips pointer files. The agent runs the check in a fresh subagent if it can start one, inline otherwise. The final check covers ownership, cross-references, and agreement with the code.

### Sweeping Dead Code

Triggers: an explicit request to find, list, audit, or sweep unused or dead code across a path, the repository, or a branch. It does not activate during implementation work. Code an edit orphans belongs to `writing-code`.

`sweeping-dead-code` carries one tool reference per language. Each holds the definition-search commands and the read-only invocation of each dead-code tool. The skill reports only and never edits, deletes, stages, or formats a project file. It:

- asks for the scope when the request names none
- enumerates every definition in scope with the stack's search commands into a JSON Lines ledger in the system temporary directory
- runs the dead-code tools the project already has, in the read-only form its tool reference gives or as a `sweep.tools` command the user approved. The tools are knip, staticcheck, deadcode, vulture, pylint, the shipmonk PHPStan extension, Psalm, and ShellCheck.
- stops the sweep when a tool run changes a tracked or unignored file
- collects plain-name, indirect-reference, and non-code evidence per row
- traces production reachability from published surfaces, executable entries, and configured entry points, and traverses test roots independently
- classifies each row `published`, `live`, `uncertain`, `test-only`, or `dead`

Every `dead` and `test-only` row goes through a refutation before the report lists it. Fresh subagents run it in batches of `sweep.refutation_batch_size` rows, using `references/refutation-prompt.md`. They get the rows without the evidence collected for them. When the host cannot start subagents, the refutation runs in the session, and the report marks those rows "refutation not independent".

## Contracts

### Extension delivery

**Handled.** Every host reads the skill's file from the project's extension directory, `<root>/extensions/software-writer/<skill>.md`, by the route `EXTENSION.md` §Delivery describes. `EXTENSION.md` §Extension Files says which root supplies the files. For a change to that path, the root order, or the lookup, review every file this search lists and update, in the same change, each one the change makes untrue:

```sh
git grep -lE 'extensions.{1,6}software-writer|\.agents.{1,8}\.pi.{1,8}\.claude' -- ':!*CHANGELOG.md'
```

Delivery details:

- pi builds the same `<project_extension>` envelope text as the Claude Code `PostToolUse` path.
- The envelope text exists in `envelope()` in `pi/index.ts` and in `inject-extension.sh`. A change to it lands in both files, and `plugin-tests/software-writer/pi/index.test.ts` compares the two byte for byte.
- Claude Code: a `tool_input` that is not an object counts as no skill invocation, and the script exits 0 without output.
- Claude Code and pi: when more than one root has an extension directory, every invocation of the four skills warns with "software-writer: extension directories found at <directories>; using <directory>. Remove the others." Claude Code shows the warning as the hook's `systemMessage`, or on stderr after the error when the extension directory or file cannot be read. pi shows it in its interface or, when pi runs without one, on stderr.

**Refused.** Delivery fails loudly when a prerequisite is missing, the hook input is not one JSON object, or the extension path is broken.

- Claude Code without `jq` on the path: the script fails on every prompt and every skill invocation. Its error is "inject-extension: jq is not on PATH; install jq to deliver software-writer extensions".
- Claude Code with hook input that is not one JSON object: the script fails with "inject-extension: stdin is not valid JSON", "stdin holds <n> JSON values", or "stdin is not a JSON object: got <type>", each followed by "(expected one hook event object)".
- Claude Code and pi: delivery fails when the chosen extension directory is not a searchable directory, for example a symlink to a missing target. Claude Code fails with "inject-extension: extension directory is not a searchable directory: <path>". pi reports it the way it reports an unreadable extension file.
- Claude Code: the script fails and names the path when it is a symlink that does not resolve, not a regular file, or not readable.
- pi: when the path exists but isn't a readable regular file, pi warns you with the path and reason. The warning appears in pi's interface or, when pi runs without one, on stderr. The extension adds the warning to the read result and marks the result as an error. On `/skill:<name>`, the hidden message carries the warning instead of the envelope.

**Not covered.** In these cases the skill runs without its extension, or with a later root's extension, and nothing warns you.

- Claude Code and pi: `<root>` or `<root>/extensions` is not a searchable directory, for example a regular file or a symlink that does not resolve. The host cannot reach that root's extension directory, so the root does not count.
- If you enter `/skill:<name>` while the agent is working, pi queues the command. That run gets no extension. Send the command when the agent is idle.
- If you install the package with `pi install -l`, pi loads it only after you trust the project.
- A user or project skill with the same name as one of the four skills takes precedence. That skill gets no extension.
- If the path to the package's skill directory contains a double quote (`"`), `/skill:<name>` gets no extension. The extension, like pi's own skill-block parser, cannot read that location. A read of the skill's `SKILL.md` still gets it.

### Named values

**Handled.** Each named value a skill body cites with an inline default has a row with the same default in `EXTENSION.md` §Recognized Named Values. A name shared across skills appears in the table of each skill that cites it. Adding, renaming, or retiring a named value changes the skill body and that table in the same edit.

**Refused.** None. The skills reject no assignment. `EXTENSION.md` §Mechanism 1: Named Values describes how a skill treats a name its table does not list.

**Not covered.** No automated check compares the tables with the skill bodies. A drifted row documents a name or default the skill no longer uses.

### Stack and framework references

**Handled.** Each language and each test framework has its own reference file across `writing-code`, `writing-tests`, and `sweeping-dead-code`. A test framework gets its own file even when it is the only one for its stack, and never folds into a sibling's file. Some reference files are copies of a source under the repository's `templates/` directory.

- Each language's indirect-reference forms come from `templates/indirect-references/<stack>.md`. The copies sit in all three skills.
- Each test framework's referenced-by-name forms come from `templates/test-references/<stack>/<framework>.md`. The copies sit in `writing-tests` and `sweeping-dead-code`.

**Refused.** A copy that differs from its source fails the file-sync check. [Repository layout](../../docs/development.md#repository-layout) describes the check and how to refresh the copies.

**Not covered.** No check compares the routing tables with the framework files. A new test framework needs a reference file and a `templates/test-references/` source with its two manifest pairs. It also needs rows in the routing tables of `writing-tests` Step 1 and `sweeping-dead-code` Step 2. A missing routing row leaves the framework unused, and no check fails.

## Quirks

None of the four skills pins a model or effort level, so they run on whatever model the session uses. `sweeping-dead-code` spawns its refutation subagents on the session's model and pins none.

pi loads its own extensions from `.pi/extensions/`, so it treats that directory in its working directory as a project resource that needs trust. In interactive mode, a `.pi/extensions/software-writer/` directory makes pi ask whether you trust the project, unless a saved decision, an extension, a command-line option, or a `defaultProjectTrust` other than `ask` decides it. Print, JSON, and RPC modes do not ask. Trust does not change which extension files the package's pi extension reads.

The Claude Code hook looks for extension directories only in `CLAUDE_PROJECT_DIR`. pi also searches the parent directories up to the git root, so the two hosts can pick different extension directories.

Codex reads the extension file paths that `AGENTS.override.md` names and does not warn about several extension directories. After you move the extension directory to another root, run the setup skill again so the override names the new paths.

## Tests

[Testing](../../docs/development.md#testing) in the development guide lists the suites and the commands that run them.

Skill-body changes have no automated tests. Validate them by invoking each skill in a scratch project twice. Without an extension file, the skill must run on its universal defaults. With one, it must apply the extension through its extension contract, delivered in the envelope.
