# software-writer-extension-setup: agent notes

## Before editing

- Raise the `software-writer` range in `.claude-plugin/plugin.json` when the setup writes content an older `software-writer` reads differently or ignores (README §Compatibility with software-writer)
- The skill's pi version check uses the pi floor from the root README (README §Compatibility with software-writer)
- The paths and `<project_extension>` blocks the skill writes follow `software-writer`'s `EXTENSION.md` §Delivery (README §Extension content)

## Navigation

- `skills/setting-up-software-writer-extension/SKILL.md`: setup workflow, probes, written paths, and host checks
- `.claude-plugin/plugin.json`: Claude Code manifest and the `software-writer` dependency range
- `.codex-plugin/plugin.json`: Codex manifest, without a dependency
