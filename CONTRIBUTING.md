# Contributing

ขอบคุณที่สนใจร่วมพัฒนา SDLC Loop / Thanks for helping improve SDLC Loop.

## Development setup

1. Fork and clone the repository.
2. Load the plugin straight from your working copy:

   ```bash
   claude --plugin-dir ./plugins/sdlc-loop
   ```

   Edits take effect in the next session, or run `/reload-plugins` inside a session.
3. Try it with `/sdlc-loop:sdlc-mode <task>` in a scratch repository.

## Before you open a pull request

```bash
sh tests/test-gate.sh
claude plugin validate . --strict
claude plugin validate ./plugins/sdlc-loop --strict
```

The tests need `jq` and `git`, and must report `0 failed`. Both validations must end with `Validation passed`.

## Guidelines

- Keep `SKILL.md` focused: routing, principles and playbooks. Put long examples in `examples/` and file shapes in `templates/`.
- A new principle needs a one-line "when it applies" note and must be referenced by at least one playbook step.
- Bump `version` in `plugins/sdlc-loop/.claude-plugin/plugin.json` and add an entry to `CHANGELOG.md` for any change users will notice. Users stay on the pinned version until it changes.
- Release by tagging: `claude plugin tag ./plugins/sdlc-loop` creates `sdlc-loop--v<version>`.
