# Changelog

All notable changes to this project are documented here. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses [Semantic Versioning](https://semver.org/).

## [1.3.0] - 2026-12-15

### Changed
- Hooks are now POSIX `sh` and `awk` scripts in `hooks/`, laid out like pstack. `python3` is no longer needed. Tested on macOS and Linux; Windows is untested.
- Tests are a shell script (`sh tests/test-gate.sh`) that uses `jq` and `git`.

### Fixed
- A command split with a trailing `\`, such as `git pu\` + `sh`, no longer slips past the Bash checks.
- A quote or `<<` inside a comment, or a quoted `#`, no longer hides a command from the Bash checks.

## [1.2.0] - 2026-12-14

### Added
- Hooks that enforce the gates in projects with `.sdlc/ACTIVE`: human-only approval lines, `intent.md` → `spec.md` → `plan.md` → code order, protection of `ACTIVE`, checks on push, PR approval, merge and deploy commands, and a session-start reminder of the current stage.
- Tests for the hook script.

### Changed
- `sdlc-mode` creates `.sdlc/ACTIVE` when work starts and asks a human to record every approval.

## [1.1.0] - 2026-12-14

Aligned with the original article, *The AI-native SDLC playbook* (Louis Claxton, Anthropic).

### Changed
- Stage-to-file mapping now matches the article: Plan produces `intent.md`, Design produces `spec.md`, Build produces `plan.md`.
- Stage 3 is now **Build** (plan mode first; no code edits until the plan is accepted) and stage 6 is now **Maintain**.
- Gates follow the article: PO accepts intent, PO signs off spec (tech lead for higher risk), engineer accepts plan, code owner approves PR, release manager authorizes production.
- Test stage collects evidence (test and build output, screenshots, evals) and forbids editing tests to make them pass.
- Maintain stage uses tiered responses against `bands.yaml`: 1σ log, 2σ read-only diagnosis, 3σ propose a PR or pre-approved runbook.
- Circular loop diagram in the README.

### Added
- `REVIEW.md` and `bands.yaml` templates.
- "Getting started as a team" section in both READMEs.

## [1.0.0] - 2026-12-14

### Added
- `sdlc-mode` router skill with non-negotiables, 11 principles, routing table and six playbooks.
- Templates for `intent.md`, `spec.md`, `plan.md` and `CLAUDE.md` rules.
- Worked example in `examples/.sdlc/export-csv/`.
- Marketplace manifest for one-command install in Claude Code.
- GitHub Action that validates the marketplace and plugin on every push.
