# Releasing

Both plugins and the npm package share one release version. Run the checks in [Development](development.md#testing) before pushing a `v<version>` tag. Claude Code and Codex users install from the repository, as [Install](../README.md#install) shows.

## Version bumps

Set the release version in these files:

- `package.json`, then `package-lock.json` through `npm install --package-lock-only`
- `plugins/software-writer/.claude-plugin/plugin.json` and `plugins/software-writer/.codex-plugin/plugin.json`
- `plugins/software-writer-extension-setup/.claude-plugin/plugin.json` and `plugins/software-writer-extension-setup/.codex-plugin/plugin.json`
- `version:` in `plugins/software-writer-extension-setup/skills/setting-up-software-writer-extension/SKILL.md`
- `version:` in `plugins/software-writer/skills/sweeping-dead-code/SKILL.md`
- `version:` in `plugins/software-writer/skills/writing-code/SKILL.md`
- `version:` in `plugins/software-writer/skills/writing-docs/SKILL.md`
- `version:` in `plugins/software-writer/skills/writing-tests/SKILL.md`

In the same change, add a matching entry to `plugins/software-writer/CHANGELOG.md` and `plugins/software-writer-extension-setup/CHANGELOG.md`. A Codex manifest may carry a `+codex.<timestamp>` build suffix, and the part before `+` must equal the release version.

`.github/scripts/check-versions.sh` compares the `package.json` version with every plugin manifest and skill version. It reads both host manifests of each plugin under `plugins/*/` and every `plugins/*/skills/*/SKILL.md`. It names the file and exits 1 for a missing or empty version. CI runs it without an argument, and the publish workflow passes the tag to check it against the package version too.

## Pre-release checklist

- [ ] `claude plugin validate .` passes and the Codex marketplace add/list/install smoke test succeeds (see [Local validation](development.md#local-validation)).
- [ ] Every file under [Version bumps](#version-bumps) carries the release version before any Codex `+codex.<timestamp>` suffix. `.github/scripts/check-versions.sh` passes, and both CHANGELOGs have matching entries.
- [ ] `npm run typecheck`, `npm run lint`, and `npm test` pass.
- [ ] `.github/scripts/validate-file-sync.sh` passes.
- [ ] BATS and ShellCheck pass, `pi_e2e.bats` included.
- [ ] The release tag is `v` plus the release version.
- [ ] CI is green for the release change.

## Publishing to npm

Pushing a `v*` tag runs `.github/workflows/npm-publish.yml`. The `publish` job requires `origin/main` to contain the tagged commit. It checks the tag and file sync, then repeats the type-check, lint, Node tests, ShellCheck, and BATS.

The workflow uses npm trusted publishing (GitHub OIDC) to run `npm stage publish`. A maintainer must approve the staged version with 2FA. Use `npm stage list` to find the stage ID and `npm stage approve <stage-id>` to publish it.

Trusted publishing cannot create a package, so the first version is published by hand. The workflow skips staging when the tagged version is already on the registry.
