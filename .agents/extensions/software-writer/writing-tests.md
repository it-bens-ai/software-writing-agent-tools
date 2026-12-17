## Named-value assignments

- `project.stacks` = `typescript`, `bash`
- `tests.frameworks` =
  - `node:test` with `node:assert/strict` for `plugin-tests/software-writer/pi/*.test.ts`; `npm test` runs `node --test`, and Node strips the TypeScript types at run time, with no build step.
  - BATS core 1.14.0 with bats-support 0.3.0 and bats-assert 2.2.4 for `plugin-tests/**/*.bats`; `.github/scripts/setup-bats.sh` pins these versions and installs them into `.bats/`, and `.bats/bats-core/bin/bats -r plugin-tests/` runs them.
- `tests.skip_subjects` =
  - `plugins/software-writer/skills/**`
  - `plugins/software-writer-extension-setup/skills/**`
- `tests.fixture_sources` =
  - `makeTemporaryDirectory(t)` in `plugin-tests/software-writer/pi/temporary-directory.ts`: a temporary directory removed after the test.
  - `registerOnFakePi(extension)` in `plugin-tests/software-writer/pi/fake-pi.ts`: records the extension's event handlers.
  - `createReadTool(cwd)` from `@earendil-works/pi-coding-agent`: real read results for `tool_result` events.
  - `plugin-tests/test_helper/common_setup.bash`: `REPO_ROOT` and the bats-support and bats-assert loads.
  - `plugin-tests/software-writer/test_helper/common_setup.bash`: `common_setup`, `extension_dir [root]` (default `.agents`), `make_extension skill content [root]`, `run_post_tool_use`, `run_user_prompt`, `SCRIPT`.
  - `plugin-tests/software-writer/fixtures/pi/driver.ts`: the scripted offline model for `plugin-tests/software-writer/pi_e2e.bats`.
- `tests.parallelism` = `node --test` runs each test file in its own process and runs several files concurrently; tests inside one file run sequentially. BATS runs files and tests serially. `setup_file` in `plugin-tests/software-writer/pi_e2e.bats` runs its pi scenarios as concurrent background jobs, each with its own project directory, `HOME`, and `PI_CODING_AGENT_DIR`.

## Post-Step-6

Give a new `.bats` file a `# bats file_tags=<tags>` line directly after the shebang and load the nearest `test_helper/common_setup`: `test_helper/common_setup` in `plugin-tests/software-writer/`, `../test_helper/common_setup` in `plugin-tests/repo/`. Then read `docs/development.md` §Testing and run the commands that cover the edited files: `npm run typecheck`, `npm run lint`, and `npm test` for `.ts` files; ShellCheck and BATS for `.bats` and `.bash` files.
