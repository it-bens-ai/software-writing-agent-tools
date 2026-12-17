# Software Writer Extension Setup

## Purpose

This plugin sets up a project to extend the `software-writer` skills (`writing-code`, `writing-tests`, `writing-docs`, `sweeping-dead-code`) in Claude Code, Codex, or pi. Its skill explores the codebase and drafts the per-skill extension content with you. It then writes one shared extension file per skill under `.agents/extensions/software-writer/`, or under the `.pi` or `.claude` extension directory the project already uses.

`software-writer` owns the extension contract in its [`EXTENSION.md`](../software-writer/EXTENSION.md) and ships the Claude Code and pi delivery itself. This plugin explores, drafts, and writes the extension content, and provides the Codex delivery. [Delivery](../software-writer/EXTENSION.md#delivery) describes how each host reaches the files.

## Public API

The plugin ships one skill, `setting-up-software-writer-extension`. It defines no commands, agents, hooks, or MCP servers. [Usage](../../README.md#usage) in the root README shows how to invoke the skill on each host.

Triggers: "set up the software-writer extension", "wire up the writing-code/writing-tests/writing-docs/sweeping-dead-code extension", "re-sync the software-writer extension".

The skill detects the active host and explores the project. It looks at stacks, test infrastructure, in-repo helpers, documentation surfaces, dead-code tools, excluded paths, and entry-point conventions. It gathers evidence-backed extension proposals and refines them with you one skill family at a time.

It writes these files in the target project:

- `<root>/extensions/software-writer/writing-code.md`, `writing-tests.md`, `writing-docs.md`, `sweeping-dead-code.md`: one file per skill with a non-empty extension. Each holds named-value assignments and `## Pre-Step-N` / `## Post-Step-N` sections, the extension points the parent skills expose. The sections can include reference-like entries that cite project documentation surfaces read on demand. `<root>` is `.agents` for a new setup, or the root of the extension directory the project already has.
- On Codex, a committed root `AGENTS.override.md` section with one `<project_extension>` block per extended skill.

On Claude Code and pi, the skill writes no delivery configuration.

Re-sync mode runs when extension files already exist. The skill diffs every claim against fresh exploration findings and proposes an update for each stale entry. Stale entries include moved symbols, deleted helpers, changed parallelism or CI facts, drifted subject policies or surface taxonomies, and stale reference citations. An unchanged project produces no proposals.

## Contracts

### Extension content

**Handled.** The skill writes the extension files and, on Codex, the root `AGENTS.override.md` section in the paths and block shape that `software-writer`'s [Delivery](../software-writer/EXTENSION.md#delivery) defines. It translates free-form intent into the formal extension options the parent skills expose.

- It writes a file only for a skill whose extension is non-empty.
- It keeps unrelated content in an existing `AGENTS.override.md` and does not duplicate its own section.
- When the project has extension directories under more than one root, it asks which one to use and which files to merge into it. The plan you approve lists the merges and the deletion of the other directories, and the skill changes them only after that approval.
- It makes sure version control does not ignore these files. It does not commit them without your approval, and it reports untracked or uncommitted files as incomplete setup.

**Refused.** The skill does not encode observed bad practices. A violation of a parent skill's opinion goes into an improvement-candidates report for you, not into an extension file.

**Not covered.** The skill audits extension files only when you run it again on a project that has them. Until then, an extension file drifts silently as the codebase moves.

### Compatibility with software-writer

**Handled.** The setup writes content that the installed `software-writer` reads the same way, and it confirms delivery after writing. On Claude Code, `.claude-plugin/plugin.json` declares `software-writer` as a dependency with the minimum supported version as its range, currently `>=4.0.0`. Raise that range whenever the setup writes content that an older `software-writer` reads differently or ignores.

- Claude Code: installing this plugin also installs `software-writer`. The skill invokes an extended `software-writer` skill and checks that a `<project_extension>` block for it appears.
- pi: the skill checks `pi --version` against the pi floor in the root README's [Requirements](../../README.md#requirements). It also checks that `pi list` shows the package. It then asks you to run `/skill:<one extended skill>` in a new session and to confirm the block.
- Codex: the skill asks you to start a new session from the project root and invoke a writing skill.

**Refused.** The skill reports a failed check instead of finishing quietly.

- Claude Code: when no block appears, the skill names the skill and the expected extension file path, and stops.
- pi: when a check fails, the skill tells you to update pi or install the package, reports the setup as incomplete, and continues. When the package appears only under project packages, it tells you that pi loads it only after you trust the project.

**Not covered.** The Codex manifest declares no dependency, so installing this plugin on Codex does not install `software-writer`. Install both, as [Install](../../README.md#codex) shows.

## Quirks

The plugin name and the skill name are long on purpose, so neither activates by accident. Invoke the skill explicitly.

## Tests

No automated tests. Validate the skill's effects by hand:

- Re-run it on an already-configured project. It must change nothing.
- Run re-sync on an unchanged project. It must propose nothing.
- Inspect the resulting extension files and `AGENTS.override.md`.
- On pi, run `/skill:<one extended skill>` in a new session and check that a `<project_extension>` block for it appears.
