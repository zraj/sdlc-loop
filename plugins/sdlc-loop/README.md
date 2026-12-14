# SDLC Loop plugin

Router skill for Claude Code that runs work through a six-stage AI-native SDLC loop: Plan → Design → Build → Test → Deploy → Maintain. Each stage hands off through a committed Markdown file (`intent.md`, `spec.md`, `plan.md`, `REVIEW.md`, `CLAUDE.md`) and ends at a human gate, so agents can pick up the next stage while people decide intent and risk.

Install:

```text
/plugin install sdlc-loop --marketplace zraj/sdlc-loop
```

Run it with `/sdlc-loop:sdlc-mode <task>`. The skill only runs when you call it.

Full documentation, install steps and a worked example: see the [repository README](../../README.md).
