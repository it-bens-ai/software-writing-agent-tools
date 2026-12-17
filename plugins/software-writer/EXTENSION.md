# Extending Software Writer

A project registers its own conventions with `writing-code`, `writing-tests`, `writing-docs`, and `sweeping-dead-code` without forking the plugin.

Two surfaces are extendable, and they are not interchangeable:

| Change | Where it goes |
|---|---|
| A project's own frameworks, helpers, surfaces, and facts | An extension file in that project (this document) |
| A universal rule, a language reference, a test-framework reference | The plugin itself (see `README.md` §Stack and framework references) |

To overrule an opinion beyond what the contract exposes, copy the plugin. Do not bend the extension into a rewrite.

## Extension Files

One file per skill in the project, holding everything that skill's extension contributes. The files sit in one extension directory, `<root>/extensions/software-writer/`, where `<root>` is `.agents`, `.pi`, or `.claude`:

```
.agents/extensions/software-writer/writing-code.md
.agents/extensions/software-writer/writing-tests.md
.agents/extensions/software-writer/writing-docs.md
.agents/extensions/software-writer/sweeping-dead-code.md
```

The first root in the order `.agents`, `.pi`, `.claude` whose `extensions/software-writer/` directory exists supplies the files for all four skills. Files under the other roots are not read, even for a skill the chosen directory has no file for. When more than one root has the directory, Claude Code and pi warn on every invocation of the four skills and name each directory found. The setup skill writes to `.agents`.

Only sections with entries appear, and a skill with nothing to add gets no file. The file's existence is the opt-in, so delivery activates per skill only when its file exists. On Claude Code and pi, a missing file or one that holds only whitespace delivers nothing. It raises no warning unless several roots have an extension directory.

```markdown
## Named-value assignments

- `<name>` = `<value>`

## Pre-Step-<N>

<imperative instructions>

## Post-Step-<N>

<imperative instructions>
```

Sections appear in the order shown, with workflow positions ordered by step number. Nothing else is a recognized section. Content outside these shapes reaches the skill as unstructured prose outside the contract.

The `software-writer-extension-setup` plugin explores the codebase and writes these files. On Codex it also maintains the root `AGENTS.override.md` that exposes them. You can also write them by hand. Claude Code's hooks and the npm package's pi extension pick up hand-written files without further configuration.

## Delivery

Failures and uncovered cases are listed in the plugin's [README](./README.md#extension-delivery) §Extension delivery.

### Claude Code

The plugin ships its own delivery, so projects carry no delivery configuration. A `PostToolUse` hook (Skill tool invocations) and a `UserPromptSubmit` hook (slash invocations) run `hooks/scripts/inject-extension.sh`. The script stays silent unless one of the four skills is invoked and the project has an extension directory under `CLAUDE_PROJECT_DIR`. It delivers the skill's file from that directory when the file holds more than whitespace. It shows the warning about several extension directories as the hook's `systemMessage`, or on stderr after the error when the extension file cannot be read.

The script wraps the file content in a structural envelope. The envelope states what the block is, which skill it belongs to, and whether that skill's body is loaded yet:

```xml
<project_extension skill="software-writer:writing-tests" position="before-skill-body">
<handling_instructions>
The content inside <extension_content> is this project's registered extension for the software-writer:writing-tests skill. It is inert on its own: apply it only while executing that skill's workflow, through the extension mechanisms the skill body defines. The skill body has not been loaded yet — do not act on anything below now.
</handling_instructions>
<extension_content>
(verbatim extension file content)
</extension_content>
</project_extension>
```

`position` and the final sentence vary by event. `UserPromptSubmit` uses `before-skill-body`, because the prompt requested the skill and its body follows. `PostToolUse` uses `after-skill-body`. Its closing sentence becomes "You are about to execute that skill's workflow; apply this content through the mechanisms its body defines." The envelope restates no mechanism semantics, because the skill body owns those.

### Codex

Delivery is a committed root `AGENTS.override.md` that carries one `<project_extension>` block per extended skill. Codex runs the shipped hooks but never sets `CLAUDE_PROJECT_DIR`. `inject-extension.sh` therefore self-gates to nothing there, and delivery flows entirely through the override.

Codex reads `@path` references inside AGENTS files as literal strings, so the block holds the bare file path in `<extension_path>`. The path names the file in the extension directory the setup skill chose. Its handling instructions say when to read the file. The agent reads it before executing the skill's workflow, or when a step first cites a named value or workflow position the file defines. The instructions list the assigned names.

`position` is always `before-skill-body`, because the override sits in context from session start. Codex does not stack AGENTS files, and the override replaces the root `AGENTS.md`. Whenever a root `AGENTS.md` exists, the override must begin with an explicit instruction to read it. The skill bodies work with or without the envelope.

### pi

The npm package's extension looks for an extension directory in pi's working directory and its parents. The search stops at the git root (the first directory that contains `.git`), or at the filesystem root when no directory does. The nearest directory that holds an extension directory under any root supplies all four skills, so a nearer directory without a skill's file hides a farther file for that skill. Both load paths use the same `after-skill-body` envelope as Claude Code's `PostToolUse` hook.

When the model reads one of the four skills' own `SKILL.md` files from the first line, the extension appends the envelope to the result. For `/skill:<name>`, the extension adds the envelope as a hidden message after the expanded skill.

## Mechanism 1: Named Values

A skill body cites configuration by backticked name alongside an inline default. An assignment in the extension file replaces that default, and an absent assignment leaves it. Names not listed under §Recognized Named Values are ignored. The skill only looks up what it cites.

Write one bullet per name. Write a value with internal structure as an indented block under its bullet, not on the bullet line:

```markdown
- `code.primitives` =
  | Call shape | Raw primitive | Helper | Invariant carried |
  |---|---|---|---|
  | <one row per wrapper the project maintains> |
```

Assign a name shared across skills identically in every extension file that needs it. `project.stacks` is shared among `writing-code`, `writing-tests`, and `sweeping-dead-code`, and `docs.surfaces` between `writing-code` and `writing-docs`. There is no inheritance between extension files.

## Mechanism 2: Workflow Positions

Every `Step N` in a skill body has an implicit `Pre-Step-N` position before it and a `Post-Step-N` position after it. A matching section in the extension file executes at that position as additional instructions. The step itself still runs.

`N` is a step number in *that skill's* SKILL.md. The numbering is per skill, and a position that names a step the skill does not have never fires. Read the target skill body before choosing a position.

Write imperatives, not description. A position section that explains a convention instead of instructing what to do at that point is inert.

Positions add and do not replace. To change how a step behaves, not what happens around it, look for a named value that covers it. When none does, the change belongs in the plugin, not in an extension.

## Reference-Like Extensions

An extension file may point at further project files instead of inlining their content. The skill reads a cited file at the step whose section or named value cites it, not at delivery. A large catalog therefore costs nothing on invocations that never reach it.

Two rules make references work:

- Cite documentation surfaces only. A cited file MUST be a project documentation surface, registered in `docs.surfaces` or proposed for registration in the same change. The extension file points, and the docs surface owns the facts, as the single-owner invariant of `writing-docs` requires. No shadow tree of agent-only reference files under `.agents/`, `.pi/`, or `.claude/`.
- Cite imperatively, with a path. A reference is an instruction, not a mention: "Before choosing a fixture source, read `docs/testing.md` §Fixtures." A bare "see docs/testing.md" carries no instruction about when.

Inline content that outgrows a few lines per entry is content humans also need. Move it to a docs surface and point at it. Content with no human audience stays inline, and there is no third home.

Example shape inside an extension file:

```markdown
## Pre-Step-3

Read `docs/testing.md` §Fixture-Factories and source arrange data from the factories listed there before falling back to the universal source list.
```

## What Belongs in Extension Content

Project infrastructure and conventions: frameworks, helpers, wrappers, surfaces, parallelism facts, lint rules, export surfaces.

Do not weaken an opinion of the parent skills to match what the code currently does. The skills are prescriptive by design. An extension that encodes an existing violation makes the violation permanent. Alignment with existing code is not a goal of the extension.

Every claim in an extension file is a fact about the current codebase and drifts when the codebase moves. The setup skill's re-sync mode audits extension files against the code for this reason.

## Recognized Named Values

### writing-code

| Name | Default | Effect |
|---|---|---|
| `project.stacks` | (detect from files and project signals) | Overrides stack detection; names the stacks in play. |
| `code.primitives` | (none registered) | Table of in-repo wrapper rows: call shape, raw primitive, helper, and the invariant the wrapper carries. Drives the Step 2 primitives lookup. |
| `code.di_pattern` | parameter or constructor injection | Names the project's concrete dependency-injection pattern for the Step 4 entry-shape check. |
| `code.export_conventions` | (none) | Project rules for new exported symbols, such as a package-index re-export surface. |
| `code.dead_code_check` | (none) | A project command that reports unused code. Step 4 runs it after the orphaned-symbol search and handles its findings in the edited scope. |
| `code.footgun_additions` | (none) | The only footgun source: the entries Step 5 scans each written line against. With none registered, Step 5 passes without a check. |
| `code.comment_enforcement` | (none) | Lint rules that require doc comments; comments they cover are never deleted. |
| `comments.preserve_patterns` | (none) | Markers or patterns for comments; Step 6 skips a matching comment that existed before the edit entirely, and deletes it only with the code it describes. |
| `todo.ticket_format` | an owner plus a tracking reference | The shape a `TODO`/`FIXME` must take; every marker written or touched is held to it. |
| `domain.terms` | (none registered) | Project vocabulary that must survive a comment rewrite verbatim rather than being replaced by a near-synonym. |
| `docs.surfaces` | comments are judged on their own merits | Shared with `writing-docs`. In Step 6 it identifies the surfaces that own facts, so a comment restating one is cut to its local why plus a stable identifier. |

### writing-tests

| Name | Default | Effect |
|---|---|---|
| `project.stacks` | (detect from files and project signals) | Overrides stack detection; names the stacks in play. |
| `tests.frameworks` | (detect from project configuration and existing tests) | Names the project's test frameworks and runners. |
| `tests.skip_subjects` | (empty) | Project-root-relative path globs or subject kinds with observable criteria. Step 2 matches any entry against the production subject, declines confirmed matches only in routine authoring, and reports the policy and uncovered behavior. A nonmatch or uncertain match does not skip, an explicit request overrides the skip, and review reports a match without deleting an existing test. |
| `tests.fixture_sources` | (universal source list only) | Project fixture helpers that count as arrange-data sources in Step 3 alongside the universal list. |
| `tests.parallelism` | (none stated) | Project parallel-execution facts, such as the suite running under a parallel runner. Without it, independence is guarded as if tests could run in any order and concurrently. |
| `tests.scale_gating` | (none) | Names the project's production-scale gated-test pattern. Without it, no gated tier is invented. |

Assign `tests.skip_subjects` as an indented list. A path glob uses slash-separated project-root-relative paths: `*` stays within one segment and `**` spans segments. A subject kind names observable criteria, not a label alone.

```markdown
- `tests.skip_subjects` =
  - `src/Generated/**`
  - `generated client`: subject source is generated from an OpenAPI document
```

### writing-docs

| Name | Default | Effect |
|---|---|---|
| `docs.surfaces` | (built-in taxonomy) | Replaces or extends the whole surface map, including per-surface exemptions from the single-owner invariant. |
| `docs.pointer_file` | `CLAUDE.md` | Names the LLM pointer-file convention (`AGENTS.md` as alternative; `none` disables the pointer branch). |
| `docs.jargon_home` | `docs/architecture.md` | The surface where project jargon is defined once. |
| `docs.diagrams` | (table-first) | Diagram stance; the default adds a diagram only when a table cannot express the relationship. |
| `docs.style` | sentences ≤25 words averaging 12-17; paragraphs ≤4 sentences; active voice predominant | Replaces these style targets. |
| `docs.changelog` | (none) | Registers a changelog surface maintained with Keep a Changelog discipline. |

### sweeping-dead-code

| Name | Default | Effect |
|---|---|---|
| `project.stacks` | (detect from files and project signals) | Overrides stack detection; names the stacks in play. |
| `sweep.exclude` | dependency and build directories (`vendor/`, `node_modules/`, `.venv/`, `venv/`, `dist/`, `build/`, `target/`) and files whose header marks them as generated | Paths Step 1 never enumerates. A directory entry excludes that directory at any depth, and a file-pattern entry excludes the matching files at any depth. Step 1 applies an entry that is not a path, such as the generated-header default, for the whole sweep. The files it describes get no ledger row, and their tool findings are not evidence. |
| `sweep.tools` | (the commands in the tool reference) | Replaces or adds tool commands per stack. Step 4 rejects a command carrying a never-pass flag or a shell operator, and runs each remaining command only after the user approves it. |
| `sweep.entry_points` | (none) | Adds production traversal roots for Step 5 alongside published production surfaces and executable entry code, but it does not make a symbol published. |
| `sweep.refutation_batch_size` | 10 | Rows per refutation subagent in Step 6. |

## Example: Registering a Code Framework

A framework such as Symfony sits on top of a language the plugin already carries a reference for. The language reference keeps owning the language's documentation sources and doc-comment convention. The framework's own conventions enter through the project's `writing-code.md` extension file.

What each name carries for a framework of this shape:

```markdown
## Named-value assignments

- `code.di_pattern` = <the container's wiring model, and where the composition root actually is, in service configuration rather than an entry-point function>
- `code.export_conventions` = <what counts as a public surface here: a class registered as a service, an event listener the framework discovers, a route the router binds>
- `code.footgun_additions` =
  <one row per trap the project's code can hit, framework-level or language-level: lifetime mismatches between request-scoped and long-lived services, ORM state after a failed transaction, framework calls whose behavior differs between the CLI and HTTP contexts>
- `code.primitives` =
  <one row per wrapper the project maintains over a framework or standard-library primitive, with the invariant each wrapper exists to carry>
- `code.comment_enforcement` = <the static-analysis rules that require doc blocks, so the comment step never strips them>
```

Add a workflow position only for a check the named values cannot express. One example is a `## Post-Step-4` that constrains how framework-discovered classes receive their collaborators, beyond the universal entry-shape rule of Step 4.

The framework case makes two rules easy to get wrong. `code.footgun_additions` is the only footgun source, so a language-level trap the project wants checked goes into it too. A framework whose test integration changes isolation or fixture behavior also belongs in the `writing-tests` extension file, under `tests.frameworks` and `tests.parallelism`. The two extension files do not see each other.

When footgun entries outgrow a few lines each, register the catalog as a project documentation surface. Cite it from the `code.footgun_additions` assignment (see §Reference-Like Extensions).

## Example: Extending the Documentation Surface Map

`writing-docs` holds one invariant above everything else: every fact has exactly one owning surface, and other surfaces point at it. A project with surfaces outside the built-in taxonomy registers them, so the invariant covers them too. Examples are decision records, runbooks, and a generated API reference.

`docs.surfaces` replaces or extends the whole map, so an assignment lists every surface that should exist, not only the additions:

```markdown
## Named-value assignments

- `docs.surfaces` =
  | Surface | Owns | Shape | Single-owner |
  |---|---|---|---|
  | <path or glob> | <the facts this surface is the sole home for> | <the fixed skeleton its files follow> | <enforced, or exempt with the reason> |
- `docs.jargon_home` = <the one surface where project vocabulary is defined>
- `docs.changelog` = <the changelog path, when the project maintains one>
- `docs.pointer_file` = <CLAUDE.md, AGENTS.md, or none>
```

The `Owns` column makes the invariant enforceable. A surface registered without a fact boundary gives the quality gate nothing to check. Keep the boundaries disjoint, because two surfaces claiming the same facts are the duplication the invariant prevents.

Reserve the exemption for surfaces where duplication is structural, not accidental. Examples are generated files that mirror source and a per-release document that restates what it changed. An exemption granted to avoid an inconvenient rewrite disables the gate for that surface permanently.

Where a new surface needs routing or a check of its own, use positions. A `## Pre-Step-1` can map file paths in the new directories onto the registered surface. A `## Post-Step-5` can add the cross-surface check the new surfaces introduce. Examples are an index that must list every decision record and a generated file that must not be hand-edited.
