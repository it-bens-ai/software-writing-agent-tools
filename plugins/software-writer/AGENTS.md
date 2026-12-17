# software-writer: agent notes

## Before editing

- Never edit a synced copy under `skills/*/references/stacks/`; edit its `templates/` source and run `.github/scripts/validate-file-sync.sh --fix` (docs/development.md §Repository layout)
- A new test framework gets its own reference file, a `templates/test-references/` source with two manifest pairs, and rows in the routing tables of `writing-tests` Step 1 and `sweeping-dead-code` Step 2 (README §Stack and framework references)
- The `<project_extension>` envelope text changes in `pi/index.ts` and `hooks/scripts/inject-extension.sh` together (README §Extension delivery)
- A change to the extension file path or its lookup also updates `hooks/scripts/inject-extension.sh`, `pi/index.ts`, the setup skill, and `EXTENSION.md` §Delivery (README §Extension delivery)
- A named value added, renamed, or retired in a skill body changes its row in `EXTENSION.md` §Recognized Named Values (README §Named values)

## Navigation

- `skills/<skill>/SKILL.md`: workflow, steps, and named-value defaults; the numeric style targets are the `docs.style` default in `skills/writing-docs/SKILL.md` Step 3
- `skills/writing-tests/references/`: `behavior.md` do/don't-test lists, seam patterns, preservation check, guard-clause procedure; `data.md` arrange-data sources; `shape.md` AAA and one-outcome rules; `independence.md` leak vectors
- `skills/sweeping-dead-code/references/tools/<stack>.md`: `## Definition patterns` search commands; per dead-code tool the run command, never-pass flags, findings line, and cache note
- `skills/<skill>/references/`: the other universal rules and the per-language and per-framework references
- `EXTENSION.md`: extension contract and recognized named values
- `hooks/`: Claude Code delivery; `hooks.json` holds the events and timeout, `scripts/inject-extension.sh` the envelope, gates, and failures
- `pi/index.ts`: pi delivery on skill reads and `/skill:<name>`, file lookup, and errors
- `../../templates/`: sources of the synced reference copies
