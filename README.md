![Software Writing Agent Tools](./.github/assets/social-preview.png)

# Software Writing Agent Tools

[![CI](https://github.com/it-bens-ai/software-writing-agent-tools/actions/workflows/ci.yml/badge.svg)](https://github.com/it-bens-ai/software-writing-agent-tools/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/github/license/it-bens-ai/software-writing-agent-tools)](./LICENSE)

[![Claude Code plugin](https://img.shields.io/badge/Claude_Code-plugin-D97757)](#claude-code)
[![Codex plugin](https://img.shields.io/badge/Codex-plugin-000000)](#codex)
[![Pi package](https://img.shields.io/badge/Pi-package-5A4FCF)](#pi)

Use `software-writer` to write implementation code, test behavior through public APIs, keep documentation consistent with the code, or find unused code without deleting it.

The skills run with defaults. To adapt them to your project, ask `software-writer-extension-setup` to explore the codebase and draft extension files with you.

| Plugin | Skills | Also ships or writes |
|---|---|---|
| [`software-writer`](./plugins/software-writer/) | `writing-code`, `writing-tests`, `writing-docs`, `sweeping-dead-code` | Claude Code hooks and a pi extension that deliver project extension files |
| [`software-writer-extension-setup`](./plugins/software-writer-extension-setup/) | `setting-up-software-writer-extension` | Writes the project extension files and, on Codex, a root `AGENTS.override.md` |

## Install

### Requirements

- Claude Code: `jq`, which the plugin's extension delivery script runs.
- pi: Node.js 22.19 or newer and pi 1.5.1 or newer.

### Claude Code

```bash
/plugin marketplace add it-bens-ai/software-writing-agent-tools
/plugin install software-writer@software-writing-agent-tools
/plugin install software-writer-extension-setup@software-writing-agent-tools
```

Restart Claude Code after installing or updating to load the hooks.

### Codex

```bash
codex plugin marketplace add it-bens-ai/software-writing-agent-tools
codex plugin add software-writer@software-writing-agent-tools
codex plugin add software-writer-extension-setup@software-writing-agent-tools
```

Start a new Codex task after installation.

### pi

```bash
pi install npm:@it-bens-ai/software-writing-agent-tools
```

To install from the Git repository instead:

```bash
pi install git:github.com/it-bens-ai/software-writing-agent-tools
```

The package includes all five skills and the pi extension. Run `pi list` to check that the package is configured.

## Usage

The writer skills start when a task matches their triggers, which the [writer README](./plugins/software-writer/README.md#public-api) lists.

To create the project's extension files, run the setup skill from the project root. In Claude Code:

```
/software-writer-extension-setup:setting-up-software-writer-extension
```

In pi, start a new session in the project root and run:

```
/skill:setting-up-software-writer-extension
```

In Codex, ask for it by name: "Set up the software-writer extension for this project."

## Documentation

- [Writer README](./plugins/software-writer/README.md): each skill and the delivery contract
- [Extension contract](./plugins/software-writer/EXTENSION.md): the settings and steps you can change
- [Setup README](./plugins/software-writer-extension-setup/README.md): what the setup skill writes on each host
- [Development](./docs/development.md): repository layout, hosts, tests, and CI
- [Releasing](./docs/releasing.md): version bumps and npm publishing
- `plugins/*/CHANGELOG.md`: released changes per plugin
- [`LICENSE`](./LICENSE): MIT
