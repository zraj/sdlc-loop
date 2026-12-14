<div align="center">

# SDLC Loop

**A Claude Code plugin that runs every piece of work through an AI-native SDLC loop.**
**Plan → Design → Code → Test → Deploy → Monitor, handed off through committed Markdown files.**

[![Validate plugin](https://github.com/zraj/sdlc-loop/actions/workflows/validate.yml/badge.svg)](https://github.com/zraj/sdlc-loop/actions/workflows/validate.yml)
![Version](https://img.shields.io/badge/version-1.0.0-534AB7)
![Claude Code](https://img.shields.io/badge/Claude%20Code-plugin-0F6E56)
[![License: MIT](https://img.shields.io/badge/license-MIT-lightgrey)](LICENSE)

English · [ภาษาไทย](README.md)

</div>

---

## Why

AI now writes code in hours, yet features still reach customers at the old pace. The bottleneck has moved to planning, review and deployment, which still run at human speed.

SDLC Loop turns the linear SDLC, held together by documents, tickets and sign-offs, into a **loop** where each stage hands off through an explicit committed file. Claude can pick up the next stage immediately, while humans stay above the loop and decide intent and risk at each gate.

<p align="center">
  <img src="docs/sdlc-loop.svg" alt="Six-stage SDLC loop and its handoff files" width="680">
</p>

## Features

- **Automatic routing** reads `.sdlc/<feature>/` to find the current stage and picks the right playbook.
- **Six playbooks**, each with clear steps and a gate that must pass before moving on.
- **Templates** for `intent.md`, `spec.md`, `plan.md` and `CLAUDE.md` rules.
- **Built-in guardrails**: no code before a plan, no agent approving its own PR, and a stop before anything irreversible.
- **Compounding knowledge**: when Claude makes the same mistake twice, it records a rule in `CLAUDE.md` and suggests a hook when the rule must be enforced.

## Install

Requires [Claude Code](https://code.claude.com) with plugin support.

### Option 1: marketplace (recommended)

Inside a Claude Code session:

```text
/plugin marketplace add zraj/sdlc-loop
/plugin install sdlc-loop@sdlc-loop-marketplace
```

Or from a terminal:

```bash
claude plugin marketplace add zraj/sdlc-loop
claude plugin install sdlc-loop@sdlc-loop-marketplace
```

Add `--scope project` to share the install with your team through the project's `.claude/settings.json`.

### Option 2: copy the skill

```bash
git clone https://github.com/zraj/sdlc-loop.git
cp -r sdlc-loop/plugins/sdlc-loop/skills/sdlc-mode ~/.claude/skills/
```

Copy into a project's `.claude/skills/` instead to scope it to that project.

## Usage

| Installed via | Command |
|---|---|
| Marketplace | `/sdlc-loop:sdlc-mode <task>` |
| Copied skill | `/sdlc-mode <task>` |

```text
/sdlc-loop:sdlc-mode add a CSV export button to the sales report
/sdlc-loop:sdlc-mode fix the login page hanging after 3 wrong passwords
/sdlc-loop:sdlc-mode production error rate spiked after this morning's deploy
```

Claude restates the goal, names the current stage, follows that stage's playbook, and stops at each gate for your approval.

> The skill sets `disable-model-invocation: true`, so it only runs when you call it. Claude never switches this mode on by itself.

## How the loop works

| Stage | What Claude does | Handoff | Gate (human decides) |
|---|---|---|---|
| 1 Plan | Clarifies the goal, then writes a spec under company rules | `intent.md` → `spec.md` | PO approves `intent.md` |
| 2 Design | Plans which files change and which tests to write | `plan.md` | Plan reviewed before any code |
| 3 Code | Implements the plan, records repeated mistakes | `CLAUDE.md` | — |
| 4 Test | Runs tests and build, fixes bugs failing-test-first | Tests in repo | Tests and build pass |
| 5 Deploy | Opens a PR reviewed by a separate AI reviewer | Pull request | Human judges intent and risk |
| 6 Monitor | Watches metrics, analyses large deviations read-only | New `intent.md` | Human approves fix or rollback |

### Files in your project

```text
your-repo/
├── CLAUDE.md                 # team knowledge and rules, grows over time
└── .sdlc/
    └── export-csv/           # one folder per piece of work
        ├── intent.md
        ├── spec.md
        └── plan.md
```

See a fully filled example in [`examples/.sdlc/export-csv/`](examples/.sdlc/export-csv/). The templates and example are written in Thai; Claude replies in whatever language you write in.

## Principles

| Group | Principle | Meaning |
|---|---|---|
| Core | Bottleneck moved | Invest in the slowest stage, not in writing code |
| | Files are the handoff | Every stage ends in a committed file, not a chat message |
| | Human above the loop | Humans decide intent and risk; AI does the rest |
| Planning | Intent before spec | Know what and why before the details |
| | Plan in docs, not code | Changing a plan is cheaper than rewriting code |
| Knowledge | Twice wrong, write it down | A repeated mistake becomes a `CLAUDE.md` rule |
| | Hooks over skills | Skills reduce mistakes; hooks make them near impossible |
| Verification | Self-check first | Tests and build pass before a human sees the work |
| | Failing test first | Fix bugs with a failing test, then keep it |
| | No self-approval | The author never approves its own work |
| Adoption | Manual first, loop later | Run stages by hand before chaining them |

## Update and uninstall

```bash
claude plugin marketplace update sdlc-loop-marketplace
claude plugin update sdlc-loop@sdlc-loop-marketplace
claude plugin uninstall sdlc-loop@sdlc-loop-marketplace
```

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md). Before opening a PR, run:

```bash
claude plugin validate . --strict
claude plugin validate ./plugins/sdlc-loop --strict
```

## Credits

- The loop is based on Anthropic's *"The AI-native SDLC playbook"* (claude.com).
- The router-skill structure is inspired by `poteto-mode` in Lauren Tan's [pstack](https://github.com/cursor/plugins/tree/main/pstack).
- This is a community project, not an official Anthropic or Cursor product.

## License

[MIT](LICENSE)
