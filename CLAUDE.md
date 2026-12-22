# CLAUDE.md

This file provides guidance to Claude Code when working with code in this repository.

## Project Overview

**flow-cli** - Pure ZSH plugin for ADHD-optimized workflow management. Zero dependencies. Standalone (works without Oh-My-Zsh or any plugin manager).

- **Architecture:** Pure ZSH plugin (no Node.js runtime required)
- **Current Version:** v7.17.3
- **Install:** Homebrew (recommended), or any plugin manager
- **Source:** `source /opt/homebrew/opt/flow-cli/flow.plugin.zsh` (via Homebrew)
- **Optional:** Atlas integration for enhanced state management
- **Health Check:** `flow doctor` for dependency verification
- **User ZSH Config:** `~/.config/zsh/` (not `~/.zshrc`)

### What It Does

- Instant workflow commands: `work`, `dash`, `finish`, `hop`
- 14 smart dispatchers (+ optional `at` bridge) — see Active Dispatchers below
- ADHD-friendly design (sub-10ms response, smart defaults)
- Session tracking, project switching, quick capture
- Teaching workflow with Scholar integration
- macOS Keychain secret management

---

## Git Workflow & Standards

Follow these workflow rules when developing for flow-cli.

### Branch Architecture

- **main**: Production. PROTECTED. No direct commits. Only merges from `dev`.
- **dev**: Planning & Integration Hub. All features start here.
- **feature/**: Isolated implementation branches (via worktrees).

**GitHub-side:** `main` has the `main-protection` ruleset (PR + required status checks). Since
2026-09-23 `dev` has a deletion-only ruleset (`protect-dev-from-deletion`, id 23893566 — no
push/PR/review rules, so GitHub does not block commits to `dev`, and the retired branch guard no longer polices them) and the repo
auto-deletes merged head branches. The `dev` ruleset is load-bearing: release PRs use `dev` as
head, and auto-delete removes an unprotected head branch on merge, so dropping it would delete
`dev` at the next `dev→main` release.

### Mandatory Workflow Steps

1. **Plan on `dev`** — `git checkout dev && git pull origin dev`. Analyze, write a `docs/specs/SPEC-*.md`, wait for approval, commit the spec to `dev`. **Never write feature code on `dev`.**
2. **Worktree + plan** — `git worktree add ~/.git-worktrees/flow-cli/<feature> -b feature/<feature> dev`, then write `ORCHESTRATE-<feature>.md` **to the worktree** (task list, file changes, verification) and commit it to the feature branch.
3. **STOP — new session required.** The dev/planning session's job ends after the worktree + ORCHESTRATE commit. Do NOT implement from it; tell the user to `cd` into the worktree and start a new `claude` session.
4. **Atomic development (in worktree)** — conventional commits (`feat:`, `fix:`, `refactor:`, `docs:`, `test:`, `chore:`). Before each commit: `./tests/run-all.sh` + verify `source flow.plugin.zsh`.
5. **Integrate** — `git fetch origin dev && git rebase origin/dev` → `./tests/run-all.sh` → `gh pr create --base dev`. After merge: `git worktree remove ...`.
6. **Release (dev → main)** — `gh pr create --base main --head dev --title "Release vX.Y.Z"`, then tag `vX.Y.Z` and push tags.

**Push after every commit.** A branch that exists only locally has exactly one copy: deleting its worktree destroys the work (this cost the `feature/ai-rewrite-trigger` spec — see issue #487).

### ABORT Conditions

1. About to commit to main -> Redirect to PR workflow
2. About to commit to dev -> Confirm if spec/planning commit
3. Push to main without a PR, or push feature code to dev without a PR -> Block, require PR (spec, planning and docs commits may be pushed to dev)
4. Working in worktree from planning session -> Stop, tell user new session
5. About to implement code after creating worktree on dev -> STOP, write orchestration plan only

**See:** `docs/contributing/BRANCH-WORKFLOW.md`

### Verifying a branch is merged

Squash merges rewrite the sha, so `git cherry` and the sha in an issue body both misreport a
merged branch as unmerged. Check two things instead: the remote tip equals the PR's `headRefOid`
(nothing added after the merge), AND the PR's `mergeCommit` is an ancestor of `dev`.

---

## Layered Architecture

flow-cli is Layer 1 of a 3-layer stack: **flow-cli** (pure ZSH, <10ms) < **aiterm** (Python CLI, rich viz) < **craft** (Claude Code plugin). flow-cli owns instant operations, session management, ADHD motivation, quick navigation, and simple dispatchers.

---

## Quick Reference

### Core Commands

```bash
work <project>    # Start session (cd + context, no editor)
work <proj> -e    # Start session + open $EDITOR
finish [note]     # End session (optional commit)
hop <project>     # Quick switch (tmux)
dash [category]   # Project dashboard (shows UPCOMING schedule section)
agenda [window]   # Forward-looking schedule (today|-w|-m|--all|--overdue|<type|cat>)
catch <text>      # Quick capture
js                # Just start (auto-picks project)
flow doctor       # Health check
flow doctor --fix # Interactive install missing tools
flow claude check # Claude Code environment health (settings, hooks, memory, CLAUDE.md)
```

### Dopamine Features

```bash
win <text>        # Log accomplishment (auto-categorized)
yay               # Show recent wins
yay --week        # Weekly summary + graph
flow goal set 3   # Set daily win target
```

### Active Dispatchers (14)

```bash
g <cmd>       # Git workflows
mcp <cmd>     # MCP server management
qu <cmd>      # Quarto publishing
r <cmd>       # R package dev
cc [cmd]      # Claude Code launcher
tm <cmd>      # Terminal manager
wt <cmd>      # Worktree management
dots <cmd>    # Dotfile management (chezmoi)
sec <cmd>     # Secret management (Keychain/Bitwarden)
tok <cmd>     # Token management (create/rotate/expire/sync→GH secrets)
teach <cmd>   # Teaching workflow
prompt <cmd>  # Prompt engine switcher
v <cmd>       # Vibe coding mode
em <cmd>      # Email management (himalaya)
at <cmd>      # Atlas bridge (project intelligence, optional)
```

**Get help:** `<dispatcher> help` (e.g., `r help`, `teach help`, `at help`)

### Teaching Subcommands

`teach` has 20+ subcommands (analyze, init, deploy, doctor, exam, macros, map, plan, style, templates, prompt, cache, profiles, migrate, validate, solution, sync, validate-r, config check/diff/show/scaffold). Doctor is two-mode (quick < 3s / `--full` 11 categories); deploy supports `--direct`/`--dry-run`/`--sync`/`--rollback` with `$$` math preflight.

→ Full reference: [`docs/guides/TEACH-DEPLOY-GUIDE.md`](docs/guides/TEACH-DEPLOY-GUIDE.md), [`docs/reference/REFCARD-DOCTOR.md`](docs/reference/REFCARD-DOCTOR.md)

---

## Project Structure

```zsh
flow-cli/
├── flow.plugin.zsh           # Plugin entry point (source to load)
├── lib/                      # Core libraries
│   ├── core.zsh              # Colors, logging, utilities (_flow_log_*, _flow_status_field)
│   ├── git-helpers.zsh       # Git integration + smart commits
│   ├── keychain-helpers.zsh  # macOS Keychain secrets
│   ├── tui.zsh               # Terminal UI components
│   └── dispatchers/          # Smart command dispatchers
├── commands/                 # Core commands (work, dash, agenda, doctor, teach-*, ...)
├── man/man1/                 # One page per dispatcher (guarded, see Development)
├── setup/ completions/ hooks/
├── docs/                     # MkDocs site; docs/internal/ excluded from nav
├── scripts/                  # Validators (check-math.zsh, check-status.zsh, release.sh)
├── templates/                # .STATUS.template (canonical shape reference)
├── tests/                    # Suites + fixtures/demo-course/ (STAT-101, for E2E)
└── .archive/                 # Archived Node.js CLI
```

**Where to look first:** [`MASTER-DISPATCHER-GUIDE.md`](docs/reference/MASTER-DISPATCHER-GUIDE.md) (dispatchers),
[`MASTER-API-REFERENCE.md`](docs/reference/MASTER-API-REFERENCE.md) (functions),
[`MASTER-ARCHITECTURE.md`](docs/reference/MASTER-ARCHITECTURE.md) (system), `.STATUS` (current work).

---

## Development

**Add a command:** core → `commands/<name>.zsh`; dispatcher subcommand → `lib/dispatchers/<name>-dispatcher.zsh`. Use helpers (`_flow_log_*`, `_flow_find_project_root`, `_flow_detect_project_type`); add `completions/_<name>`; every dispatcher MUST have a `_<cmd>_help()` using `lib/core.zsh` colors. New dispatcher = a `command + keyword + options` case block.

**New dispatcher = new man page:** add `man/man1/<cmd>.1` (model `g.1`); `tests/test-manpage-version-sync.zsh` fails CI on a missing page or `.TH` version drift. Details: [`ZSH-COMMANDS-HELP.md`](docs/internal/conventions/code/ZSH-COMMANDS-HELP.md) (Man Pages).

**After changes:** update `MASTER-DISPATCHER-GUIDE.md` + `QUICK-REFERENCE.md` + `mkdocs.yml`.

**Release:** `./scripts/release.sh X.Y.Z` → commit → PR `dev → main` → tag after merge. It bumps `flow.plugin.zsh` FLOW_VERSION, `package.json`, `README.md`, `CLAUDE.md`, and every `man/man1/*.1` `.TH` line. It refuses to run unless the README and `docs/index.md` "What's New" blocks already name `vX.Y.Z` (`--check` runs the guards only; `FLOW_RELEASE_SKIP_GUARDS=1` overrides). Stage by explicit path, never `git add -A`. Docs deploy automatically on push to `main` — never run `mkdocs gh-deploy` (`.github/workflows/docs.yml` runs the deploy).

→ Dispatcher template + patterns: [`docs/reference/MASTER-DISPATCHER-GUIDE.md`](docs/reference/MASTER-DISPATCHER-GUIDE.md)

---

## Architecture Principles

1. **Pure ZSH** - Sub-10ms response, no build step, no dependencies
2. **ADHD-Friendly** - Discoverable (built-in help), consistent patterns, smart defaults, fast (cached scanning)
3. **Dispatcher Pattern** - `command + keyword + options` (e.g., `r test`, `g push`, `teach exam "Topic"`)
4. **Optional Enhancement** - Atlas integration is optional; graceful degradation (see [`docs/ATLAS-CONTRACT.md`](docs/ATLAS-CONTRACT.md) for API contract)
5. **Terminal hygiene on handoff** - Any command that runs an interactive TUI (fzf, etc.) and then execs another program MUST call **`_flow_tty_handoff_cleanup`** (`lib/core.zsh`) first, or the next TUI inherits enabled mouse/focus modes and stray query responses → garbled input. It guards on `/dev/tty`, not `[[ -t 1 ]]`, which is false when the picker's output is command-substituted. Enforced by `tests/test-terminal-hygiene-regression.zsh`.
6. **Shipped pipelines use `command`** - Dispatchers run in the user's _interactive_ shell where aliases expand at parse time, so `| tr` can execute a user's alias instead of the coreutil. Use `command tr` (etc.) in `lib/`. Enforced by `tests/test-alias-shadowing.zsh`.

---

## Testing

**Suites are registered in `tests/run-all.sh`.** Run `./tests/run-all.sh` — baseline: 0 failed, 0 timeout; the one recorded skip is a required external tool that is absent (e.g. himalaya). Reproduce any failure on `dev` and read the failing assertion before calling it pre-existing.

`run-all.sh` takes an explicit `run_test` list, not a glob — **a new suite that isn't registered there never runs in CI**, even on a green PR.

See `docs/guides/TESTING.md` for patterns, mocks, assertions, TDD workflow.

---

## Documentation

**Site:** https://Data-Wise.github.io/flow-cli/ — deploy is automatic (`docs.yml` on push to `main`).
**Build locally:** `mkdocs serve`, or `mkdocs build --strict` to catch broken links before CI.
**Key docs:** `docs/guides/`, `docs/reference/`, `docs/help/QUICK-REFERENCE.md`, `docs/CONVENTIONS.md`
**Internal:** `docs/internal/` (conventions, contributor templates — excluded from site nav)

---

## Configuration

```zsh
export FLOW_PROJECTS_ROOT="$HOME/projects"  # Project root
export FLOW_ATLAS_ENABLED="auto"             # Atlas (auto|yes|no)
export FLOW_QUIET=1                          # Suppress welcome
export FLOW_DEBUG=1                          # Debug mode

# Binary-precedence guard (drops a dispatcher that shadows a PATH binary)
export FLOW_INTENTIONAL_SHADOWS=(r mcp cc)   # Commands kept even when a same-named binary exists
export FLOW_FORCE_DISPATCHER_<NAME>=1        # Force-keep one dispatcher, e.g. FLOW_FORCE_DISPATCHER_TM
```

> **Guard caveat:** `FLOW_INTENTIONAL_SHADOWS` defaults to `(r mcp cc)` only when unset. Setting it to an empty array (`=()`) is treated as an explicit override, so `cc` (vs `/usr/bin/cc`) etc. would then be dropped — append (`+=(...)`) rather than reassign if you only want to add entries.

---

**Last Updated:** 2026-09-05
