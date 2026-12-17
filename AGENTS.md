# Software Writing Agent Tools: Agent Guide

This file routes tasks to files and lists the rules for working in the repository.

## Documentation

| Topic | File |
|---|---|
| Pitch, requirements, install commands | `README.md` |
| Hosts, layout, tests, CI | `docs/development.md` |
| Versions, checklist, npm publishing | `docs/releasing.md` |
| Writer navigation and editing rules | `plugins/software-writer/AGENTS.md` |
| Writer behavior and pi support | `plugins/software-writer/README.md` |
| Extension files, delivery, and named values | `plugins/software-writer/EXTENSION.md` |
| Setup navigation and editing rules | `plugins/software-writer-extension-setup/AGENTS.md` |
| Setup behavior per host | `plugins/software-writer-extension-setup/README.md` |
| Released changes | `plugins/*/CHANGELOG.md` |

Plugin changes start at the plugin's `AGENTS.md`.

## Rules

- Do not `git add` or commit until asked. Commit messages use conventional-commit format.
- Run the checks in `docs/development.md` §Testing before asking for review.
- Update all versions and both changelogs together for a release (`docs/releasing.md` §Version bumps).
- Every host shares `.claude/extensions/software-writer/<skill>.md`. If it changes, update `plugins/software-writer/hooks/scripts/inject-extension.sh`, `plugins/software-writer/pi/index.ts`, the setup skill, and `plugins/software-writer/EXTENSION.md` §Delivery.
- Never edit a copy listed in `.github/file-sync.manifest` directly. Edit its `templates/` source, then run `.github/scripts/validate-file-sync.sh --fix` (`docs/development.md` §Repository layout).
- The Codex and pi commands in `docs/development.md` §Local validation alter the user's Codex and pi configuration. Run them only when the task is to install locally.
- When changing `files` or `pi` in `package.json`, update `docs/development.md` §Hosts.
