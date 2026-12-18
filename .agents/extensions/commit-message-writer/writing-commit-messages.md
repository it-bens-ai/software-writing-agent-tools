## Named-value assignments

- `body.breaking_change_handoff` = `Migration steps are in the affected plugin's CHANGELOG.md.`

## Post-Step-9

Use one of these scopes: `pi` (plugins/software-writer/pi/), `hook` (plugins/software-writer/hooks/), `setup` (plugins/software-writer-extension-setup/), `docs`, `deps`, `ci`. Omit the scope when the change spans several of them or none fits.

## Post-Step-10

Remove every reference to a file that is not tracked in the repository, such as local specs, plans or decision logs; state the behaviour instead. Write no em dash; use a colon, a comma, or a new sentence.
