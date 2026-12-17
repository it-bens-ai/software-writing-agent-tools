## Named-value assignments

- `project.stacks` = `typescript`, `bash`
- `sweep.exclude` =
  - `vendor/`, `node_modules/`, `.venv/`, `venv/`, `dist/`, `build/`, `target/`
  - `.bats/`
  - files whose header marks them as generated
- `sweep.entry_points` =
  - the default export of `plugins/software-writer/pi/index.ts`: pi loads it through `pi.extensions` in `package.json`
  - `plugins/software-writer/hooks/scripts/inject-extension.sh`: `plugins/software-writer/hooks/hooks.json` runs it
  - the default export of `plugin-tests/software-writer/fixtures/pi/driver.ts`: `plugin-tests/software-writer/pi_e2e.bats` loads it with `pi -e`
  - the default export of `eslint.config.mjs`: ESLint loads it
  - `.github/scripts/check-versions.sh`: `.github/workflows/ci.yml` and `.github/workflows/npm-publish.yml` run it
  - `.github/scripts/validate-file-sync.sh`: `.github/workflows/validate-file-sync.yml` and `.github/workflows/npm-publish.yml` run it
  - `.github/scripts/setup-bats.sh`: developers run it from `docs/development.md` §Testing; CI installs BATS with `bats-core/bats-action` instead
