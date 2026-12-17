# Development

The repository root holds the `software-writing-agent-tools` marketplace and doubles as the npm package `@it-bens-ai/software-writing-agent-tools`. The root [README](../README.md) lists the plugins and their skills. Each plugin's own documentation starts at its README. Releases are covered in [Releasing](releasing.md).

## Hosts

Claude Code reads `.claude-plugin/marketplace.json` and each plugin's `.claude-plugin/plugin.json`, and Codex reads `.agents/plugins/marketplace.json` and each plugin's `.codex-plugin/plugin.json`. Both hosts use the same skills and references.

pi reads the `pi` field of the root `package.json`. `pi.skills` names both plugins' `skills/` directories, and `pi.extensions` names `plugins/software-writer/pi/index.ts`.

The `files` list includes both plugins' `skills/` directories, READMEs, and CHANGELOGs, plus the writer's `pi/` directory and `EXTENSION.md`. It excludes log files, and npm also includes the root `README.md`, `package.json`, and `LICENSE`.

Update this section whenever `files` or `pi` in `package.json` changes. [Delivery](../plugins/software-writer/EXTENSION.md#delivery) in the extension contract describes how each host delivers the project extension files.

## Repository layout

```
README.md                                   # pitch, requirements, install commands, usage
AGENTS.md                                   # Agent pointer file
LICENSE                                     # MIT license
.agents/plugins/marketplace.json            # Codex registry → both plugins
.claude-plugin/marketplace.json             # Claude Code registry → both plugins
package.json                                # pi package manifest (npm), scripts, dev dependencies
package-lock.json                           # Locked npm dependency tree
tsconfig.json                               # TypeScript type-check settings for the pi sources and tests
eslint.config.mjs                           # ESLint rules for the TypeScript sources
docs/                                       # Development and release guides
plugins/software-writer/                    # Writer skills, references, host manifests, and EXTENSION.md
plugins/software-writer/hooks/              # hooks.json and scripts/inject-extension.sh
plugins/software-writer/pi/                 # pi extension (TypeScript)
plugins/software-writer-extension-setup/    # Setup skill and host manifests
templates/                                  # Shared skill reference sources
plugin-tests/repo/                          # BATS suites for the scripts in .github/scripts/
plugin-tests/software-writer/               # BATS suites for the hooks and pi
plugin-tests/software-writer/pi/            # Node tests for the pi extension
plugin-tests/software-writer/fixtures/pi/   # Scripted model for the pi end-to-end suite
.github/file-sync.manifest                  # Source and copy paths
.github/scripts/validate-file-sync.sh       # Checks or refreshes the copies
.github/workflows/validate-file-sync.yml    # Checks file sync on GitHub
.github/scripts/setup-bats.sh               # Installs BATS into .bats/
.github/scripts/check-versions.sh           # Checks that the plugin manifests and every SKILL.md carry the package.json version
.github/workflows/ci.yml                    # Path-filtered Node and Bash tests, lint, and version check
.github/workflows/npm-publish.yml           # Stages the pi package on npm on v* tags
.github/ISSUE_TEMPLATE/                     # Issue forms
.github/assets/social-preview.png           # README header image and pi gallery preview (pi.image)
.gitignore                                  # Ignored local files, node_modules/, and .bats/
.shellcheckrc                               # ShellCheck rules
renovate.json                               # Dependency update rules
```

Both marketplace files point at the same plugin roots. Claude Code sources use `{"name": "<name>", "source": "./plugins/<name>"}`. Codex sources use `{"source": {"source": "local", "path": "./plugins/<name>"}}`. Paths are relative to the marketplace root, which is the repository root.

Each source and copy pair in `.github/file-sync.manifest` maps a file under `templates/` to one under `plugins/`. Never edit a copy directly. Edit its source and run `.github/scripts/validate-file-sync.sh --fix` to refresh the copies.

CI runs the script in check mode. There it exits 1 and names each copy that differs from its source (`DRIFT`), is missing (`MISSING`), or is not a regular file (`NOT_FILE`). `--fix` does not remove a copy path that is not a regular file. Remove it, then rerun `--fix`.

## Commits

Commit messages use the conventional-commit format. An agent stages and commits only when the user asks.

## Testing

Run every check below from the repository root before asking for review, with `jq`, ShellCheck, and the `claude` CLI on the path. Replace `v4.0.0` with the tag for the version under test.

```bash
npm ci
npm run typecheck
npm run lint
npm test
./.github/scripts/setup-bats.sh
.bats/bats-core/bin/bats -r plugin-tests/
find plugins plugin-tests .github/scripts -type f \( -name '*.sh' -o -name '*.bats' -o -name '*.bash' \) -exec shellcheck --shell=bash --format=gcc {} +
./.github/scripts/check-versions.sh
./.github/scripts/check-versions.sh v4.0.0
./.github/scripts/validate-file-sync.sh
claude plugin validate .
```

`npm test` runs `plugin-tests/software-writer/pi/*.test.ts`. The tests register the extension's event handlers with `plugin-tests/software-writer/pi/fake-pi.ts` and use pi's own read tool.

BATS tests the Claude Code hooks in `plugin-tests/software-writer/inject_extension.bats`. The suites in `plugin-tests/repo/` test the sync script (`validate-file-sync.bats`), the version check (`check-versions.bats`), and the BATS installer (`setup-bats.bats`).

`plugin-tests/software-writer/pi_e2e.bats` runs `node_modules/.bin/pi` offline with the scripted model in `plugin-tests/software-writer/fixtures/pi/driver.ts`. It tests a clone of the working tree for Git installs and a packed tarball for npm installs. For each install, it checks that pi lists all five skills.

It checks project extension delivery on a model-triggered read of `SKILL.md` and on `/skill:<name>`, one test per skill. For the Git install, it also checks that an extension path that is a directory makes pi warn on stderr.

The suite needs GNU `timeout` or `gtimeout`. When `node_modules/.bin/pi` is missing, it fails if `CI` is set and skips otherwise. Run it alone with:

```bash
.bats/bats-core/bin/bats plugin-tests/software-writer/pi_e2e.bats
```

## CI

CI in `.github/workflows/ci.yml` runs on pushes to `main` and on pull requests. It runs only when a change touches one of these paths:

- `plugins/**`, `plugin-tests/**`, `.github/scripts/**`
- `.github/workflows/ci.yml`, `.github/workflows/npm-publish.yml`
- `.shellcheckrc`, `.gitignore`, `package.json`, `package-lock.json`, `tsconfig.json`, `eslint.config.mjs`

Documentation-only changes outside those paths do not trigger CI.

The `bash` job runs the checks in this workflow that do not depend on pi, once, on Ubuntu. It installs `jq` and runs the version check and ShellCheck 0.12.0. It then runs every BATS suite except the pi end-to-end tests, selected with `--filter-tags '!pi-e2e'`.

The `pi` job runs `npm ci` on Ubuntu with Node.js 26. The `oldest` matrix entry then installs pi and `pi-ai` at 1.5.1 and verifies both installed versions. The `latest` entry keeps the versions pinned in `package.json`. Both entries install `jq` and run the type-check, lint, and Node tests. They run the pi end-to-end tests, selected with `--filter-tags pi-e2e`, against their own pi version.

When raising the minimum pi version, update `pi-version` in `ci.yml`, the root [Requirements](../README.md#requirements), and the version check in the setup skill's `SKILL.md`.

The `bash` and `pi` jobs install BATS core 1.14.0 with bats-assert 2.2.4 and the action's default bats-support. `.github/scripts/setup-bats.sh` pins bats-support 0.3.0 for local runs.

The `node-floor` job runs `npm ci`, the type-check, and the Node tests on Node.js 22.19.0, the lowest release `engines.node` in `package.json` allows. It fails when `engines.node` is not `>=` that release. A rule in `renovate.json` keeps Renovate from raising it. To raise the floor, edit the job's `node` value, `engines.node`, that rule's `matchCurrentValue`, and the root [Requirements](../README.md#requirements).

The separate `validate` job in `.github/workflows/validate-file-sync.yml` checks the copies against their sources. It runs manually or on pushes and pull requests targeting `main` that change `templates/**`, `plugins/**`, the manifest, the sync script, or that workflow.

## Local validation

Run the Codex marketplace smoke test and install the working tree into pi from the repository root. These commands change your Codex and pi configuration. Run them only when the task is to install the working tree locally.

```bash
codex plugin marketplace add "$PWD"
codex plugin list --available --json
codex plugin add software-writer@software-writing-agent-tools
codex plugin add software-writer-extension-setup@software-writing-agent-tools
pi install "$PWD"
pi list
```

Run `pi remove "$PWD"` from the same directory to remove the local package.
