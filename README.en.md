<div align="center">

# SDLC Loop

**A Claude Code plugin that runs every piece of work through an AI-native SDLC loop.**
**Plan → Design → Build → Test → Deploy → Maintain, handed off through files committed to git.**

[![Validate plugin](https://github.com/zraj/sdlc-loop/actions/workflows/validate.yml/badge.svg)](https://github.com/zraj/sdlc-loop/actions/workflows/validate.yml)
![Version](https://img.shields.io/badge/version-1.1.0-534AB7)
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
- **Templates** for `intent.md`, `spec.md`, `plan.md`, `REVIEW.md`, `bands.yaml` and `CLAUDE.md` rules.
- **Built-in guardrails**: no code edits before the plan is accepted, no agent approving its own PR or pushing to main, and a stop before anything irreversible.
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
| 1 Plan | Clarifies the goal with the originator and drafts the intent | `intent.md` | Product owner accepts or rejects |
| 2 Design | Writes the spec from the intent, guided by org standards | `spec.md` | PO signs off; tech lead for higher-risk work |
| 3 Build | Writes the plan in plan mode, then implements it | `plan.md` + `CLAUDE.md` | Engineer accepts the plan before any code edit |
| 4 Test | Runs tests, build and evals; fixes bugs failing-test-first | Test output, screenshots, eval results | Tests and evals meet the bar |
| 5 Deploy | Opens a PR reviewed against the review policy | Pull request + `REVIEW.md` | Code owner approves the PR; release manager authorizes production |
| 6 Maintain | Compares metrics with `bands.yaml`: 1σ log, 2σ diagnose read-only, 3σ propose a PR | New `intent.md` | On-call triages; fixes go through PR review |

### Files in your project

```text
your-repo/
├── CLAUDE.md                 # team knowledge and rules, under one page
├── REVIEW.md                 # PR review policy, owned by the tech lead
├── bands.yaml                # normal ranges for production metrics
└── .sdlc/
    └── export-csv/           # one folder per piece of work
        ├── intent.md
        ├── spec.md
        └── plan.md
```

See a fully filled example in [`examples/.sdlc/export-csv/`](examples/.sdlc/export-csv/). The templates and example are written in Thai; Claude replies in whatever language you write in.

## Getting started as a team

The article recommends starting with the plays that need nothing else in place. Stages are modular, so adopt them in any order.

1. Agree on an `intent.md` template and have a product owner use it.
2. Run `/init`, trim the generated `CLAUDE.md` to day-one essentials, and commit it.
3. Pick one inconsistently enforced policy and encode it as a skill.
4. List the approval gates that must survive and express each as a hook.
5. Start with two or three parallel sessions via `claude --worktree <name>`, adding more only while review keeps up.

## Principles

| Group | Principle | Meaning |
|---|---|---|
| Core | Bottleneck moved | Invest in the slowest stage, not in writing code |
| | Files are the handoff | Every stage ends in a committed file, not a chat message |
| | Human above the loop | Humans decide intent and risk; AI does the rest |
| Planning | Intent before spec | Know what and why before the details |
| | Plan in docs, not code | Changing a plan is cheaper than rewriting code |
| Knowledge | Twice wrong, write it down | A repeated mistake becomes a `CLAUDE.md` rule |
| | Hooks over skills | Skills reduce mistakes; hooks make them near impossible. Gates that must survive become hooks |
| Verification | Self-check first | Tests, build and evals pass before a human sees the work |
| | Failing test first | Fix bugs with a failing test, keep it, never edit tests to make them pass |
| | No self-approval | The author never approves its own work |
| Adoption | Manual first, loop later | Start with `intent.md` and `CLAUDE.md`, then chain the stages |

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

- The loop, handoff files and gates follow [*The AI-native SDLC playbook*](https://claude.com/resources/articles/the-ai-native-sdlc-playbook) by Louis Claxton, Anthropic (August 21, 2026).
- The router-skill structure is inspired by `poteto-mode` in Lauren Tan's pstack.
- This is a community project, not an official Anthropic or Cursor product.

## License

[MIT](LICENSE)
