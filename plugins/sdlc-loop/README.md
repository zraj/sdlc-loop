# SDLC Loop plugin

Router skill for Claude Code that runs work through a six-stage AI-native SDLC loop: Plan → Design → Build → Test → Deploy → Maintain. Each stage hands off through a committed Markdown file (`intent.md`, `spec.md`, `plan.md`, `REVIEW.md`, `CLAUDE.md`) and ends at a human gate, so agents can pick up the next stage while people decide intent and risk.

Install:

```text
/plugin install sdlc-loop --marketplace zraj/sdlc-loop
```

Run it with `/sdlc-loop:sdlc-mode <task>`. The skill only runs when you call it.

Hooks enforce the approval, order, code, push, merge and deploy gates, only in projects that have `.sdlc/ACTIVE` (created by the mode). They are `sh` and `awk` scripts (tested on macOS and Linux, not Windows), fail open if they cannot run, can be bypassed by Bash file writes, and do not replace branch protection.

Full documentation, install steps and a worked example: see the [repository README](../../README.md).
