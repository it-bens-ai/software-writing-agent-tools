Read `README.md` in this directory first.

## Directory & File Structure

```
plugins/software-writer/
├── .claude-plugin/plugin.json
├── .codex-plugin/plugin.json
├── AGENTS.md
├── CHANGELOG.md
├── EXTENSION.md
├── README.md
├── hooks/
│   ├── hooks.json                     # PostToolUse (Skill) + UserPromptSubmit delivery hooks
│   └── scripts/
│       └── inject-extension.sh        # self-gating extension delivery with structural envelope
├── pi/index.ts                       # pi extension that delivers project extension files
└── skills/
    ├── writing-code/
    │   ├── SKILL.md
    │   └── references/
    │       ├── comments.md
    │       ├── primitives.md
    │       └── stacks/
    │           ├── {bash,go,python,typescript,php}.md
    │           └── {bash,go,python,typescript,php}-indirect-references.md
    ├── writing-tests/
    │   ├── SKILL.md
    │   └── references/
    │       ├── behavior.md
    │       ├── data.md
    │       ├── shape.md
    │       ├── independence.md
    │       └── stacks/                    # one file per test framework, plus its referenced-by-name list
    │           ├── go/{stdlib-testing,testify,ginkgo-gomega,indirect-references}.md
    │           ├── go/{stdlib-testing,testify,ginkgo-gomega}-referenced-by-name.md
    │           ├── python/{pytest,unittest,indirect-references}.md
    │           ├── python/{pytest,unittest}-referenced-by-name.md
    │           ├── typescript/{vitest,jest,node-test,mocha,indirect-references}.md
    │           ├── typescript/{vitest,jest,node-test,mocha}-referenced-by-name.md
    │           ├── php/{phpunit,pest,indirect-references}.md
    │           ├── php/{phpunit,pest}-referenced-by-name.md
    │           ├── bash/{bats,indirect-references}.md
    │           └── bash/bats-referenced-by-name.md
    ├── writing-docs/
    │   ├── SKILL.md
    │   └── references/
    │       ├── anti-slop-check.md
    │       ├── surface-shapes.md
    │       ├── writing-style.md
    │       └── pointer-file.md
    └── sweeping-dead-code/
        ├── SKILL.md
        └── references/
            ├── refutation-prompt.md
            ├── tools/{bash,go,python,typescript,php}.md
            └── stacks/
                ├── {bash,go,python,typescript,php}/indirect-references.md
                ├── go/{stdlib-testing,testify,ginkgo-gomega}-referenced-by-name.md
                ├── python/{pytest,unittest}-referenced-by-name.md
                ├── typescript/{vitest,jest,node-test,mocha}-referenced-by-name.md
                ├── php/{phpunit,pest}-referenced-by-name.md
                └── bash/bats-referenced-by-name.md
```

## Component Overview

Claude Code runs `hooks/scripts/inject-extension.sh` on `PostToolUse` (matcher `Skill`) and `UserPromptSubmit`; the script stays silent for every other skill, prompt, or project. The pi extension in `pi/index.ts` delivers the same project extension files. See `EXTENSION.md` §Delivery for the envelope and host-specific behavior.

The plugin defines no commands, agents, or MCP servers. `sweeping-dead-code` uses `references/refutation-prompt.md` for independent refutation when it can start fresh subagents. Step 4 of `writing-docs` runs `references/anti-slop-check.md` in a fresh subagent when available, inline otherwise. The companion `software-writer-extension-setup` plugin writes project extension files.

## Key Navigation Points

| Task | Primary File | Key Concepts |
|------|--------------|--------------|
| Modify a workflow shape, step body, or named-value default | `skills/<skill>/SKILL.md` | Digraph, Steps 1-N, extension contract, named values |
| Modify universal comment classification | `skills/writing-code/references/comments.md` | Classification table, load-bearing why, negative invariant, regex exception, tightening floor, doc-comment contract, stable identifiers |
| Modify the primitives table shape or decision test | `skills/writing-code/references/primitives.md` | `code.primitives` rows, missing-wrapper rule |
| Modify universal test rules | `skills/writing-tests/references/{behavior,data,shape,independence}.md` | Do/don't-test lists, seam patterns, preservation check, guard-clause procedure, arrange-data sources, AAA and one-outcome rules, leak vectors |
| Modify a language's documentation sources or doc-comment convention | `skills/writing-code/references/stacks/<stack>.md` | One file per language |
| Modify a language's indirect-reference forms | `templates/software-writer/indirect-references/<stack>.md` (repo root) | Source of truth for the copies in `writing-code`, `writing-tests`, and `sweeping-dead-code`; refresh them with `.github/scripts/validate-file-sync.sh --fix`, which CI runs in check mode. Never edit a copy |
| Modify a test framework's table construct | `skills/writing-tests/references/stacks/<stack>/<framework>.md` | One file per framework; the table construct line |
| Modify a test framework's referenced-by-name forms | `templates/software-writer/test-references/<stack>/<framework>.md` (repo root) | Source of truth for the `<framework>-referenced-by-name.md` copies in `writing-tests` and `sweeping-dead-code`; refresh them with `.github/scripts/validate-file-sync.sh --fix`. Never edit a copy |
| Modify a language's definition patterns or dead-code tool invocations | `skills/sweeping-dead-code/references/tools/<stack>.md` | `## Definition patterns` search commands; per tool the run command, never-pass flags, the findings line naming which entries are dead-code findings, and a cache note where a tool writes one |
| Modify the refutation subagent's prompt | `skills/sweeping-dead-code/references/refutation-prompt.md` | Read-only fence, candidate rows, indirect and test-side forms, per-row verdict |
| Add support for a new test framework | `skills/writing-tests/references/stacks/<stack>/<framework>.md` + the routing table in `skills/writing-tests/SKILL.md` Step 1 + a `templates/software-writer/test-references/<stack>/<framework>.md` template with its two manifest pairs + the table in `skills/sweeping-dead-code/SKILL.md` Step 2 | A framework gets its own file even when it is the only one for its stack; never fold it into a sibling's file |
| Modify documentation surface shapes | `skills/writing-docs/references/surface-shapes.md` | README shapes, Handled/Refused/Not covered, §Limitations anti-pattern |
| Modify pointer-file rules | `skills/writing-docs/references/pointer-file.md` | Existence gate, skeleton, per-bullet decision test, companion-file rule |
| Modify writing-style rules | `skills/writing-docs/references/writing-style.md` | Heading rule, jargon discipline, diagram stance; the numeric targets are the `docs.style` default in `skills/writing-docs/SKILL.md` Step 3 |
| Modify the prose check in `writing-docs` Step 4 | `skills/writing-docs/references/anti-slop-check.md` | Scope, rules, corrected text, and list of changes |
| Add, rename, or retire a named value | `skills/<skill>/SKILL.md` + `EXTENSION.md` | The recognized-values tables must match the names and inline defaults cited in the skill bodies |
| Document how projects extend the skills | `EXTENSION.md` | Extension file layout, delivery, both mechanisms, reference-like extensions, named-value tables, worked examples |
| Change the delivery envelope, gating, or failure behavior | `hooks/scripts/inject-extension.sh` | `<project_extension>` envelope, position variants, silent gates vs loud failures |
| Change delivery events or timeout | `hooks/hooks.json` | `PostToolUse` matcher `Skill`, `UserPromptSubmit` |
| Change pi extension delivery | `pi/index.ts` | Skill reads, `/skill:<name>` expansion, file lookup, and error reporting |

## Testing

See `docs/development.md` §Testing at the repository root for setup and test commands.

BATS runs the Claude Code delivery tests in `plugin-tests/software-writer/inject_extension.bats` and the pi end-to-end suite in `plugin-tests/software-writer/pi_e2e.bats`. For the pi extension, `npm test` runs `plugin-tests/software-writer/pi/*.test.ts` with `node:test`.

Skill-body changes have no automated tests. Validate them by invoking each skill in a scratch project without an extension file (universal defaults) and in a project with one (extension contract, envelope delivery).
