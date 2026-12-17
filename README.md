![Software Writing Agent Tools](./.github/assets/social-preview.png)

# Software Writing Agent Tools

[![CI](https://github.com/it-bens-ai/software-writing-agent-tools/actions/workflows/ci.yml/badge.svg)](https://github.com/it-bens-ai/software-writing-agent-tools/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/github/license/it-bens-ai/software-writing-agent-tools)](./LICENSE)

[![Claude Code plugin](https://img.shields.io/badge/Claude_Code-plugin-D97757)](#claude-code)
[![Codex plugin](https://img.shields.io/badge/Codex-plugin-000000)](#codex)
[![Pi package](https://img.shields.io/badge/Pi-package-5A4FCF)](#pi)

Use `software-writer` to write implementation code, test behavior through public APIs, keep documentation consistent with the code, or find unused code without deleting it.

The skills run with defaults. To adapt them to your project, ask `software-writer-extension-setup` to explore the codebase and draft extension files with you. Both plugins moved here from `it-bens/ai-tools` in version 4.0.0.

## Components

| Plugin | Skills | Also ships or writes |
|---|---|---|
| [`software-writer`](./plugins/software-writer/) | `writing-code`, `writing-tests`, `writing-docs`, `sweeping-dead-code` | Claude Code hooks and a pi extension that deliver project extension files |
| [`software-writer-extension-setup`](./plugins/software-writer-extension-setup/) | `setting-up-software-writer-extension` | Writes the project extension files and, on Codex, a root `AGENTS.override.md` |

## Requirements

- Claude Code: `jq`. The plugin's extension delivery script runs it.
- pi: Node.js 22.19 or newer and pi 1.5.1 or newer.

## Install

### Claude Code

```bash
/plugin marketplace add it-bens-ai/software-writing-agent-tools
/plugin install software-writer@software-writing-agent-tools
/plugin install software-writer-extension-setup@software-writing-agent-tools
```

The setup plugin declares `software-writer` as a dependency. Restart Claude Code after installation to load the hooks.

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

## Documentation

The [writer README](./plugins/software-writer/README.md) describes when each skill runs. The [extension contract](./plugins/software-writer/EXTENSION.md) lists the settings and steps you can change. The [setup README](./plugins/software-writer-extension-setup/README.md) describes what the setup skill writes on each host.

[Development](./docs/development.md) covers the repository layout, hosts, tests, and CI. [Releasing](./docs/releasing.md) covers version bumps and npm publishing.

## License

[MIT](./LICENSE).
