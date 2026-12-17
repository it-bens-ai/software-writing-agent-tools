Read `README.md` in this directory first.

## Directory & File Structure

```
plugins/software-writer-extension-setup/
├── .claude-plugin/plugin.json
├── .codex-plugin/plugin.json
├── AGENTS.md
├── CHANGELOG.md
├── README.md
└── skills/
    └── setting-up-software-writer-extension/
        └── SKILL.md
```

## Component Overview

This plugin provides:

- **Skill** (`skills/setting-up-software-writer-extension/`): explores the target project, drafts evidence-backed extension proposals (inline and reference-like), refines them conversationally, writes the per-skill extension files under `.claude/extensions/software-writer/`, and provisions the Codex `AGENTS.override.md` delivery. On pi it checks the pi version and the package listing and writes nothing beyond the extension files. Re-sync mode audits existing extension files for drift.

**No commands, agents, hooks, or MCP servers.** Skill-only plugin.

## Relationship to software-writer

The `software-writer` plugin owns the extension contract in its `EXTENSION.md` (extension file layout, both mechanisms, reference-like extensions, one Recognized Named Values table per skill) and ships the Claude Code and pi delivery itself (its hooks on Claude Code, its pi extension in the `@it-bens-ai/software-writing-agent-tools` package on pi). This plugin executes the *exploration, drafting, and writing* of extension content, plus the Codex delivery. On Claude Code, `.claude-plugin/plugin.json` declares `software-writer` as a dependency with the minimum supported version as its `version` range, currently `>=4.0.0`; raise that range whenever the setup writes content that an older `software-writer` reads differently or ignores.

## Key Navigation Points

| Task | Primary File | Key Concepts |
|------|--------------|--------------|
| Modify the setup workflow | `skills/setting-up-software-writer-extension/SKILL.md` | Fresh vs re-sync mode, pi version and package checks, probe checklists, prescriptive guard, reference-like entries, conversational refinement |
| Modify canonical paths or delivery | `skills/setting-up-software-writer-extension/SKILL.md` | `.claude/extensions/software-writer/<skill>.md`, root `AGENTS.override.md`, pi delivery check |

## Testing

No automated tests. The skill's effects are validated by re-running it on an already-configured project (idempotent no-op), running re-sync on an unchanged project (no proposals), inspecting the resulting extension files and `AGENTS.override.md`, and on pi running `/skill:<one extended skill>` in a new session to check that a `<project_extension>` block for it appears.
