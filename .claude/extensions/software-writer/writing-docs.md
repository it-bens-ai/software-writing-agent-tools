## Named-value assignments

- `docs.surfaces` =
  | Surface | Owns | Shape | Single-owner |
  |---|---|---|---|
  | `README.md` | Pitch, component list, requirements, install commands per host, usage, documentation index | Root README | enforced |
  | `docs/development.md` | Host manifests and `package.json` `files`/`pi` fields, repository layout and file sync, commit conventions, test commands, CI, local validation | Reference guide, one `##` section per topic | enforced |
  | `docs/releasing.md` | Version bumps, pre-release checklist, npm publishing | Reference guide, one `##` section per topic | enforced |
  | `plugins/software-writer/README.md`, `plugins/software-writer-extension-setup/README.md` | One plugin's purpose, public API (skills and their behavior), contracts, quirks, and manual validation steps | Module README | enforced |
  | `plugins/software-writer/EXTENSION.md` | Extension contract: extension file layout, delivery per host, both mechanisms, reference-like extensions, recognized named values, project jargon | Reference guide, one `##` section per topic | enforced |
  | `AGENTS.md`, `plugins/software-writer/AGENTS.md`, `plugins/software-writer-extension-setup/AGENTS.md` | Pointers into the surfaces above; no facts of their own | LLM pointer file | enforced |
  | `plugins/software-writer/CHANGELOG.md`, `plugins/software-writer-extension-setup/CHANGELOG.md` | Released changes per plugin | Keep a Changelog | exempt: each release entry restates the change it ships |
- `docs.pointer_file` = `AGENTS.md`
- `docs.jargon_home` = `plugins/software-writer/EXTENSION.md`
- `docs.changelog` = `plugins/software-writer/CHANGELOG.md`, `plugins/software-writer-extension-setup/CHANGELOG.md`

## Post-Step-5

For every heading renamed in this edit, search Markdown anchor links to it (`#<slug>`, such as `README.md#requirements`) in `README.md`, `docs/`, and `plugins/`, and update each link in the same edit.
