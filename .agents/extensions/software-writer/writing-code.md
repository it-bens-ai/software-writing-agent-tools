## Named-value assignments

- `project.stacks` = `typescript`, `bash`
- `code.di_pattern` = The default export `softwareWriter(pi: ExtensionAPI)` in `plugins/software-writer/pi/index.ts` is the composition root: it registers the event handlers, and each handler receives pi's `ExtensionContext` (`cwd`, `hasUI`, `ui`) per event. Bash scripts take their input from arguments, stdin, and environment variables such as `CLAUDE_PROJECT_DIR`.
- `code.export_conventions` = `plugins/software-writer/pi/index.ts` exports only its default extension factory, which pi loads through `pi.extensions` in `package.json`; every other symbol stays module-local. The pi extension imports `@earendil-works/*` packages only as types, because `package.json` declares no `dependencies`; `@earendil-works/pi-coding-agent` is a peer dependency that pi provides.
- `code.footgun_additions` =
  | Trap | Do instead |
  |---|---|
  | pi discards a `tool_result` or `before_agent_start` handler's result when the handler throws | Catch the failure inside the handler, warn the user, and return the error text as the result, as `delivery()` in `plugins/software-writer/pi/index.ts` does |
  | A `tool_result` handler result that sets `content` alone makes pi drop the read tool's `structuredContent` | Return `structuredContent: event.structuredContent` next to the replaced `content` |
  | The `<project_extension>` envelope text exists twice: `envelope()` in `plugins/software-writer/pi/index.ts` and `plugins/software-writer/hooks/scripts/inject-extension.sh` | Change both in the same edit; the parity test in `plugin-tests/software-writer/pi/index.test.ts` compares them byte for byte |
- `comments.preserve_patterns` =
  - `// eslint-disable-next-line <rule> -- <reason>`
  - `# shellcheck disable=<codes>`
  - `// @ts-check`
  - `# bats file_tags=<tags>` and `# bats test_tags=<tags>`
  - `# <version>` after a SHA-pinned `uses:` line in `.github/workflows/*.yml` (Renovate reads it)
- `domain.terms` = extension file, envelope, `<project_extension>`, named value, workflow position, `Pre-Step-N`, `Post-Step-N`, reference-like extension, delivery, self-gate, re-sync mode, single-owner invariant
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

## Post-Step-4

When the edit changes the extension file path `<root>/extensions/software-writer/<skill>.md`, the root order `.agents`, `.pi`, `.claude`, or its lookup, run the search in `plugins/software-writer/README.md` §Extension delivery and update, in the same change, each listed file the edit makes untrue. When the edit changes the envelope text in `plugins/software-writer/pi/index.ts` or `plugins/software-writer/hooks/scripts/inject-extension.sh`, change it in both files in the same edit.
