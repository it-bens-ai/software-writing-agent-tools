# software-writing-agent-tools: agent notes

Plugin changes start at the plugin's `AGENTS.md`.

## Before editing

- Never edit a copy listed in `.github/file-sync.manifest`; edit its `templates/` source and run `.github/scripts/validate-file-sync.sh --fix` (docs/development.md §Repository layout)
- A change to the extension file path `<root>/extensions/software-writer/<skill>.md`, the root order, or its lookup updates every file the search in plugins/software-writer/README.md §Extension delivery lists (plugins/software-writer/README.md §Extension delivery)
- A release sets every version and adds both changelog entries in one change (docs/releasing.md §Version bumps)
- Run every check before asking for review (docs/development.md §Testing)
- Stage and commit only when the user asks; messages use conventional-commit format (docs/development.md §Commits)
- Run the Codex and pi commands that alter the user's configuration only when the task is a local install (docs/development.md §Local validation)
- A change to `files` or `pi` in `package.json` updates the hosts section (docs/development.md §Hosts)

## Navigation

- `README.md`: pitch, requirements, install commands, usage
- `docs/development.md`: hosts, repository layout, commits, tests, CI, local validation
- `docs/releasing.md`: version bumps, pre-release checklist, npm publishing
- `plugins/software-writer/`: writer skills, hooks, and pi extension
- `plugins/software-writer/EXTENSION.md`: extension contract and recognized named values
- `plugins/software-writer-extension-setup/`: setup skill
- `plugins/*/CHANGELOG.md`: released changes per plugin
