# Changelog

All notable changes to flow-cli will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [Unreleased]

### Fixed

- `em` understands himalaya 2 and 3 version text, and `em folders`, `em create-folder` and `em delete-folder` work with both. `em delete-folder` deletes by exact name, so a mailbox alias in the himalaya config cannot send it to another folder.
- `em watch start` is turned off and exits 69: himalaya 2 and 3 have no watch command. `em watch stop`, `status` and `log` still work
- The `flow doctor --fix` email setup wizard and the sample configs in the docs wrote himalaya 1 settings, which himalaya 2 loads without any server and himalaya 3 refuses. They now work with both
- `em send`, `em reply` and `em forward` work with himalaya 2 and 3. `em` opens the editor and asks before sending, and sends exactly the recipients, subject and text shown in the preview
- `em reply --all` exits 69 on himalaya 2, which has no reply-all. Forwards on himalaya 2 leave attachments out, and the preview says so
- A mail that went out but could not be copied to the Sent folder is reported as sent, so it is not sent twice
- The vim modeline `em` added to drafts is no longer sent as part of the email
- `em reply --prompt` no longer uses an older cached draft instead of the new instructions
- `em respond --folder` replies to messages in that folder, not to the same ID in the default one
- Backslashes in email text and AI drafts (such as `\beta`) are no longer changed
- Listing, searching, reading, flagging, moving, deleting, restoring, snoozing and attachments in `em` work with himalaya 2 and 3, and show himalaya's own error when they fail instead of reporting success or an empty inbox
- `em snooze` never moved the mail, because it passed the folders in the wrong order. It now moves first and records the snooze only if that worked
- `em move`, `em restore` and `em delete` fail when himalaya reports that an ID matched nothing
- `em pick <folder>` acts on that folder, not the default one
- `em inbox` columns no longer shift for read mail, and `em calendar` shows the event it parsed
- `flow doctor` names the default himalaya account and allows 20 seconds for the IMAP check
- `em` shows himalaya's own error when a folder command fails, and the folder picker no longer reports a failed move as done
- The send preview shows the whole body, not only its first lines
- `em forward` checks the original again before sending and stops if it is not the message in the preview
- A message that himalaya only queued is reported as queued, and an interrupted send exits 130 and says it may have gone out
- `em reply` with `--no-ai` or `FLOW_EMAIL_AI=none` makes no AI call, and refuses `--prompt` instead of ignoring it
- `em undo` of a flag uses the folder the flag was set in. After a move that failed partway it moves back only what moved, and it refuses when two messages share a Message-ID
- `em respond --review --dry-run` opens no drafts
- `em snooze` checks that it can write its list before it moves the mail
- `em attach get` finds attachments with unusual names, and `em read` shows a partly readable message with himalaya's error
- The `flow doctor --fix` email setup refuses values that would break the config, and keeps the old config if writing the new one fails
- `focus`/`catch`/`crumb`/`win --help` no longer written as data (#524, #525)
- `claude-sync` commits what it adds and skips only `flow-test-sandbox` memory directories (#529-#531)
- Test runner prints the last 40 lines of a failing suite, and `stat` flavor detection works with uutils on Ubuntu CI (#534, #536)
- Test suites that write via `$PWD` run in a sandboxed working directory (#526, #527)
- Docker completions `fpath` is set before `compinit` (#535)

### Changed

- `em` needs himalaya 2.0 or newer: with 1.x, no himalaya or an unreadable version, commands that use it exit 69 and say why. `em doctor` and `flow doctor` check for 2.0.0
- `em delete --purge` erases only mail that is already in the trash folder, after you type `yes`; from any other folder it exits 69
- `FLOW_EMAIL_TRASH_FOLDER` has no default: `em` asks the mail server which folder is the trash. Setting it saves that call, a few seconds per delete
- `em find` searches for the literal phrase
- `em undo` finds moved mail by its Message-ID and moves back all of it or nothing. `em move` lists the source folder first to record those, which adds a few seconds
- The live `em` test suite runs only with `FLOW_TEST_REAL_HIMALAYA=1` and `FLOW_TEST_EM_ACCOUNT` set (#542)
- Claude aliases point at `~/.claude-personal`; `claude-work`/`cc-work` remain as deprecated forwards; `claude-use` picks the account for Codex-delegated jobs (#538, #539)
- `R` is aliased to `arf` and the radian config was dropped from the shipped `zshrc` (#533)

## [7.17.3] — 2026-09-09 — zshrc/zshenv fixes + docs currency

### Fixed

- **`DC_API_KEY` was a hardcoded literal in `zsh/.zshrc`**, committed to a public repo since
  2025-12-17. Now loads from macOS Keychain like every other secret in the file. The exposed
  value stays in git history (a rewrite is optional/secondary); the key itself is confirmed dead
  — no consumer anywhere in the dev-tools workspace reads `$DC_API_KEY`, and its issuing provider
  could not be identified, so rotation at the provider was not pursued further.
- **Non-interactive shells never actually loaded flow-cli.** `zsh/.zshenv`'s guard pointed at
  `~/.zsh/plugins/flow-cli/flow-cli.plugin.zsh`, a path that predates the Homebrew install and no
  longer exists — silently no-op'ing since the 2025-12-23 plugin migration. Repointed at
  `/opt/homebrew/opt/flow-cli/flow.plugin.zsh`, matching what `.zshrc` already used correctly for
  interactive shells. Scripts, cron jobs, and Claude Code's own shell tool now get `dash`, `work`,
  `status`, etc.
- **`EDITOR`/`VISUAL` were inconsistent across contexts** — `emacsclient` in `.zshenv`
  (non-interactive default) vs `nvim`/`emacs` in `.zshrc` (interactive override), under a stale
  comment that matched neither. Unified on `nvim` for both, declared once in `.zshenv` (which
  always loads before `.zshrc`).
- **Five PATH exports in `.zshrc` had no existence guard** (pyenv, zsh-claude-workflow commands,
  emacs bin, homebrew bin, openjdk bin) — re-sourcing `.zshrc` (nested shells, `exec zsh`) grew
  `PATH` with duplicate entries each time. Guarded with the same
  `[[ ":$PATH:" == *":<dir>:"* ]] ||` pattern `.zshenv` already used for `.local/bin`.

### Changed

- Removed a dead, fully-commented-out "Antigravity Workflow Plugin Hooks" block from `zsh/.zshrc`
  that still referenced the pre-migration `/Users/dt/` path.
- Bumped `actions/setup-python` 6 → 7 in CI. (#500)
- Synced `README.md`'s and `docs/index.md`'s "What's New" sections to the current release —
  README's had drifted 7 releases behind (still describing v7.10.1).

## [7.17.2] — 2026-09-05 — CI hardening + PATH fix

### Fixed

- **`uv` tool shims (radian, arxiv_latex_cleaner) were installed but unreachable.** `~/.local/bin` is
  where `uv` installs them, but nothing in the zsh config put that directory on `PATH`. Added to
  `.zshenv` (not `.zshrc`) so non-interactive shells — scripts, Claude Code — resolve them too,
  guarded against unbounded growth across nested shells. (#513)
- **The Homebrew tap release workflow's direct push to `main` started failing (GH006)** once
  `Data-Wise/homebrew-tap` enabled branch protection. The workflow now pushes a
  `bot/flow-cli-<version>` branch, opens a PR, and enables auto-merge so it lands once the tap's
  required checks pass. (#499)

### Changed

- **The tap release App token is now scoped to `contents: write` + `pull-requests: write`**
  instead of inheriting every permission the App's installation holds on `homebrew-tap` — the
  two permissions the job actually uses (formula push, PR open/auto-merge). (#514)
- **Dependabot's `github-actions` updates now target `dev` explicitly.** Without a
  `target-branch`, dependabot re-derives the base from the repo default (`main`) and resets it on
  every rebase, so a manual PR retarget could never stick. (#515)
- **Dropped the npm dependabot ecosystem.** `package.json` has no runtime dependencies — only 3
  devDependencies that never reach a user, since flow-cli ships as zsh through Homebrew. Of the
  last 16 npm dependabot PRs, 9 were closed unmerged; the 3 github-actions updates in the same
  window all merged and covered real security surface. (#515)
- Bumped `prettier` 3.9.4 → 3.9.6 and `lint-staged` 17.0.8 → 17.4.1 (devDependencies only). (#512, #515)

## [7.17.1] — 2026-08-23 — alias-proof shipped pipelines

### Fixed

- **A user alias on a coreutil could hijack shipped pipelines.** Dispatchers run in the user's
  _interactive_ shell, where aliases are live and expand at parse time. On a machine with
  `tr='track-activity report'`, every `... | tr -d ' '` in `lib/` ran that command instead, and its
  output landed in the variable where a count belonged — `teach deploy --dry-run` printed
  `Would deploy Monthly Terminal Report (2026-08):` instead of `Would deploy 675 files:`. All 101
  pipeline sites across 34 files now use `command tr`, which bypasses aliases and functions.
  Guarded by `tests/test-alias-shadowing.zsh`, including a negative control so the test cannot pass
  vacuously if the environment stops reproducing the hijack.

## [7.17.0] — 2026-08-23 — teach deploy safety + CI coverage

### Added

- **`em undo`** — single-step undo of the last `em star`/`flag`/`unflag`/`move` action (1-hour window, no multi-level undo stack). Uses `lib/em-cache.zsh`'s existing cache API.
- **`em move --recent <ID>...`** — quick-pick the target folder from the last 3 move destinations, no `fzf` required.
- **Centralized `ALIASES` section in `em help`** — single-source list of all short-form command aliases, instead of scattered per-command mentions.

### Fixed

- **`teach deploy --dry-run` now reports what it is NOT showing** — because a dry run skips the
  uncommitted-changes handler, its file list is committed work only. A real deploy would offer to
  commit dirty files first and ship them too, so the plan could silently understate what would
  deploy. It now names the count of excluded uncommitted files.

- **`teach deploy --direct` now merges with `--no-ff`** — without it a deploy of N draft commits
  fast-forwards production to draft's own tip, leaving no single commit that represents the
  deploy. `teach deploy --rollback` reverts the deploy's commit, so on a fast-forwarded deploy it
  could only undo the last of the N. `git-helpers.zsh` already assumed otherwise, filtering "merge
  commits from `--no-ff` deploys" when detecting production conflicts. Covered by
  `tests/test-teach-deploy-merge-topology.zsh`, which asserts the production tip has two parents
  and that the second is draft's tip. Note that draft and production legitimately point at the
  same commit AFTER a deploy — the deploy syncs draft from production — so ref equality is not
  evidence of a fast-forward; parent count is.

- **`teach deploy --dry-run` is now read-only and no longer blocked in CI mode** — `ci_mode`
  auto-detects whenever stdin is not a TTY, so every automation or agent caller gets it. In that
  mode two preflight conditions aborted the run _before the plan could render_: "production has new
  commits" and "uncommitted changes". Neither can affect a dry run, which mutates nothing. The
  uncommitted-changes handler had a worse edge: interactively it **prompts to commit**, and a pty
  wrapper (`script -q /dev/null …`) answers the default `Y` and silently creates a real commit —
  observed once against a live course repo. Both mutation-oriented gates now skip when `dry_run` is
  true; real deploys still abort on both, asserted by controls in
  `tests/test-teach-deploy-dryrun-readonly.zsh` (10 assertions, each checking repository state
  before and after).

- **`em move` was broken in production** — `_em_move` and its adapter `_em_hml_move` were each defined twice in the same file (zsh's last-definition-wins semantics), and the two live (later) definitions were incompatible with each other: the live `_em_move` called `_em_hml_move` with a numeric message ID in the source-folder position. Every `em move <ID> <folder>` call would attempt to move a message from a non-existent folder named after the ID. Removed the dead pair, kept the multi-ID interface (`em move <FOLDER> <ID>...`) that matches `em move --help`, `MASTER-DISPATCHER-GUIDE.md`, and the existing (previously unregistered) `tests/test-em-move-restore.zsh`. That test file — which would have caught this — was never wired into `tests/run-all.sh`; it is now.
- Corrected a dozen-plus stale `em move <ID> [FOLDER]` / `em flag <ID> # Alias for em star` references across `docs/help/QUICK-REFERENCE.md`, `docs/reference/MASTER-DISPATCHER-GUIDE.md`, `docs/reference/REFCARD-EMAIL-DISPATCHER.md` (which had both a stale and a correct `em move` row), `docs/guides/EMAIL-DISPATCHER-GUIDE.md`, `docs/guides/EMAIL-COOKBOOK.md`, and `man/man1/em.1` — all inherited the same wrong interface the code bug had.

### Changed

- **CI now runs 60 suites that had never executed on a runner** — `tests/run-all.sh` takes an
  explicit list rather than a glob, so 118 `test-*.zsh` files were wired into nothing. Audited:
  74 pass locally, of which 60 also pass on `ubuntu-latest`; those 60 run in a new non-blocking
  `Extended Suite` soak job (`tests/run-extended.sh`). The 14 that need brew/atlas/keychain are
  excluded and named in that file, with the fix noted (exit `77`, the clean-skip code).
- **`CHANGELOG.md` and `docs/CHANGELOG.md` parity is now gated** on the `[Unreleased]` section
  (`tests/test-changelog-parity.zsh`), so an entry can no longer land in one file only. The two
  files have pre-existing bidirectional drift in their historical sections — 23 versions only in
  root, 41 only in `docs/`, and of 33 shared only 12 have identical bodies — which needs a human
  and is deliberately not auto-reconciled.
- **Docs build is gated.** `mkdocs.yml` gains `strict: true`, so broken links fail the build
  instead of deploying; `docs.yml` runs `gh-deploy --force` on push. `scripts/lint-docs.sh` now
  runs in CI as advisory. Fixed a real bug there: `.markdownlintignore` is a markdownlint-cli **v1**
  file while the script runs cli2, which never read it — the intent to skip `.archive/` was inert,
  accounting for 49 of the reported errors.

## [7.16.0] — 2026-07-07 — agy em-ai backend + em ADHD-UX fixes

### Added

- **`agy` (Antigravity CLI) as an em-ai backend** — added ahead of `gemini` in the fallback
  chain (`claude → agy → gemini → none`). `agy`'s output is automatically cleaned (it appends
  an unrequested status-block footer with no clean-output flag to suppress it) and
  sanity-checked before use, since `agy` has been observed to exit successfully with a canned
  response on degenerate input rather than failing loudly. `gemini` is retained as a legacy
  backend for existing `FLOW_EMAIL_AI=gemini` configs — Google's gemini CLI is deprecated
  upstream in favor of Antigravity/`agy`, but nothing is removed here.

- **`tests/test-teach-dispatcher-characterization.zsh`** — 35 routing checks that mock action functions and verify every public `teach <cmd>` path before and after the split.
- **`em help <topic>`** — filter help output to one section (`inbox`, `compose`, `organize`, `manage`, `safety`, `ai`, `search`) instead of the full ~90-line dump; unrecognized topics list the valid names. No-arg `em help` output is unchanged.
- **`em help`'s SAFETY section** now documents the three confirmation tiers (`[y/N/e]` / type `yes` / type folder name) as an intentional graduated-friction design, not an incidental discovery.

### Fixed

- **`em flag`/`em star` dead-code bug** — a duplicate `case` label in `em()`'s dispatcher silently made `em flag` always resolve to the one-way `_em_flag` handler, never the toggle `_em_star` handler its `star|flag)` alias implied. Fixed the routing; `em flag`/`em unflag` remain one-way batch operations, `em star` remains the toggle — now also extended to accept multiple IDs like `flag`/`unflag` already did. See `docs/specs/SPEC-em-ux-refactor-2026-07-07.md`.

### Changed

- **Modular `teach` dispatcher** — `lib/dispatchers/teach-dispatcher.zsh` is now a 307-line loader that sources 10 focused modules under `lib/dispatchers/teach/` (main, content, help, init-config, slides, style, backup, status, archive, map). The monolithic 5,611-line file is gone; characterization tests in `tests/test-teach-dispatcher-characterization.zsh` guard routing behavior.
- **`flow handoff <slug>`** — scaffolds a structured `docs/planning/HANDOFF-<slug>.md` for
  transferring context between Claude chat/planning sessions and Claude Code sessions (or
  between Claude Code sessions across a context reset). Pre-fills the Relevant Files section
  from `git diff --name-only` against a base branch, refuses to overwrite an existing handoff,
  and optionally files a GitHub issue (`--issue`) from the same content. See
  `docs/commands/handoff.md` and `docs/planning/PROPOSAL-claude-chat-to-code-handoff.md` for
  the rationale.

## [7.15.0] — 2026-07-02 — Homebrew distribution health + doc gap fills

### Added

- **`doctor` INSTALLATION section** — detects Homebrew distribution failures that leave a user silently on a broken or stale install: opt/Cellar symlink integrity (installed-but-unlinked), shell-loaded version vs. installed Cellar keg drift, and flow-cli's own man pages losing a case-insensitive name collision to another formula (the class of bug fixed in homebrew-tap PR #135). Skips silently for non-Homebrew installs.
- **`docs/guides/WORKFLOW-COOKBOOK.md`** — daily and weekly routine cookbook with a Mermaid diagram, 13 recipes (7 daily, 6 weekly) each sourced from the real command it documents.
- **Command docs for `ref`, `setup`, `tutorial`** (`docs/commands/`) — the last 3 user-facing commands flagged undocumented by `docs/DOC-DASHBOARD.md`, now wired into the MkDocs nav.
- **`sec tutorial` subsection** (`docs/SECRET-MANAGEMENT.md`) — documents the 7-lesson interactive token/secret management tutorial.

### Fixed

- **`MASTER-DISPATCHER-GUIDE.md` `claude` section** — was stale at checks C1-C6 since v7.13.0 shipped C7-C11 and the `flow claude watch` daemon (PR #475); synced synopsis, check table, exit codes, and dependencies.

### Changed

- **Homepage (`docs/index.md`) reorganized for scan-ability** — the flat 8-card "Next Steps" grid is now three labeled clusters ("New here?" / "Solve a specific problem" / "Already using it?"); surfaced `setup`, `tutorial`, `ref`, and the new Workflow Cookbook, none of which were linked from the homepage; trimmed the "What's New" admonition from 5 dense bullets to 2 headline items + a changelog pointer.

## [7.14.0] — 2026-07-02 — planning-coordination: shared accessors + dark-ready atlas agenda + .STATUS enforcer

### Added

- **Breadcrumbs** (`mkdocs.yml`): enabled `navigation.path` — renders clickable trail (Home > Section > Page) above each doc page title
- **Instant prefetch** (`mkdocs.yml`): enabled `navigation.instant.prefetch` — prefetches pages on link hover for faster perceived navigation
- **MkDocs validation block** (`mkdocs.yml`): `validation.nav.omitted_files: warn` and `validation.links.anchors: warn` now surface silent issues on `mkdocs build`
- **`not_in_nav` block** (`mkdocs.yml`): marks `ATLAS-CONTRACT.md` and six adhd template files as intentionally out of nav (accessible via links, suppresses omitted_files warnings)
- **`tok mint`** — Generate short-lived GitHub App installation tokens (`ghs_`)
  (`lib/dispatchers/tok-dispatcher.zsh`). Reads `github_app_id` and
  `github_app_private_key` from Keychain, builds an RS256 JWT, resolves the
  org installation, and exchanges for a `ghs_` token. Supports `--org`,
  `--dry-run`, and `--verbose` flags. Interactive `tok mint setup` wizard for
  one-time credential storage ([#479](https://github.com/Data-Wise/flow-cli/issues/479)).
- **Shared `.STATUS`/project accessors** (`lib/core.zsh`): `_flow_status_field`, `_flow_resolve_project_path`, `_flow_suggest_project` — replace 4 divergent `.STATUS` field readers, 2 project-path resolvers, and 5 project-suggestion scans with one implementation each, guarded by a byte-parity characterization suite. `dash`, `morning`, `next`, `capture`, and `agenda` now share the same accessors instead of reimplementing them.
- **Atlas agenda source, dark-ready** (`lib/schedule.zsh`): `_schedule_atlas_items` — a third, capability-probed schedule source (alongside `.STATUS` `## Schedule:` blocks and teach-config) that will surface atlas-tracked deadlines (`Task.dueDate`) once atlas ships an `agenda` command. Ships as tested, inert code — no atlas release implements it yet, so this is a silent no-op today. See `docs/ATLAS-CONTRACT.md` (`atlas agenda`, proposed).
- **`agenda` routed through the shared schedule pipeline** (`lib/schedule.zsh`, `commands/agenda.zsh`): `_schedule_window_records` gained `category`/`keep_holidays` parameters so `agenda`'s collect→filter→sort→holiday-drop chain is now the same shared pipeline `dash`/`morning`/`today`/`week` already use. Added a `(date, label, project)` dedupe pass — the first duplicate-possible scenario now that a third source exists.
- **`.STATUS` template + warn-only schema checker**: `templates/.STATUS.template` documents the canonical `.STATUS` shape (header fields, `## Schedule:` grammar, `## daily_goal:`, `## Active Worktrees`, session-log convention); `scripts/check-status.zsh` validates it as a warn-only `lint-staged` pre-commit check (prints violations, never blocks — flow-cli-scoped, not an ecosystem standard).

### Fixed

- **`internal/*.md` exclude glob** (`mkdocs.yml`): narrowed from `internal/*.md` (Python fnmatch matches subdirectories) to the specific file `internal/EM-V2-ARCHITECTURE.md` — previously silently excluded public pages `internal/conventions/adhd/README.md` and `GIF-GUIDELINES.md`
- **Broken link** (`docs/guides/EMAIL-DISPATCHER-GUIDE.md`): removed References entry linking to `internal/EM-V2-ARCHITECTURE.md` which is excluded from the site
- **CONTRIBUTING.md deploy instruction**: replaced incorrect `mkdocs gh-deploy --force` step with note that docs auto-deploy via CI (manual deploy is blocked by branch guard)
- **DOCUMENTATION-STYLE-GUIDE.md**: updated `--strict` link-check reference to `mkdocs build` (validation block replaces `--strict`); added MkDocs Configuration section documenting breadcrumbs, `not_in_nav`, `exclude` plugin, and the fnmatch footgun
- **`$path` → `$project_path` bug** (`commands/morning.zsh`, `commands/adhd.zsh`): `next`/`morning` read ZSH's PATH-tied `$path` array instead of the `project_path` field the project resolver actually emits — `.STATUS` focus/progress and the project-type icon were silently blank or wrong for every project with nonzero progress. Landed as an isolated pre-step ahead of the shared-accessor refactor above.
- **`_flow_where_fallback` crash** (`lib/atlas-bridge.zsh`): `local status=...` crashed (`status` is a zsh read-only special variable, even as a function-local) — `at where` never actually printed `Status:`/`Focus:`. Fixed as an unavoidable side effect of the shared-accessor migration above.

## [7.13.0] — 2026-06-19 — flow claude: C7-C11 checks + watch daemon

### Added

- **C4 two-tier threshold** (`commands/claude.zsh`): >100 lines → WARN "approaching 180-line limit"; >180 lines → ERROR "exceeds 180-line hard limit" (was a single >100 check)
- **C7 per-project CLAUDE.md audit**: scans `$FLOW_CLAUDE_PROJECTS_ROOT` (default: `~/projects`) up to depth 4; warns on files >180 lines or version refs that don't match `git describe --tags`; injectable via `FLOW_CLAUDE_PROJECTS_ROOT`
- **C8 orphaned memory dirs**: decodes `~/.claude/projects/` slug names back to filesystem paths (`/a-b-c` → `/a/b/c`); warns on stale dirs whose decoded path no longer exists
- **C9 rules drift**: checks that every `~/.claude/rules/*.md` stem is referenced in `~/.claude/CLAUDE.md`; warns on unreferenced rules
- **C10 missing hook files**: parses `settings.json` hook commands; errors on any absolute-path script that isn't present on disk
- **C11 plugin health**: checks `~/.claude/plugins/*/plugin.json` exists and is valid JSON (skips `cache/` subdir); warns on broken plugins
- **`flow claude watch [--interval N] [--stop] [--status]`**: background health watcher — runs `flow claude check` on a configurable interval (default: 30 min), writes state to `~/.flow/claude-health-state.json`, and fires a desktop notification via `terminal-notifier` when status changes between pass/warn/error; gracefully silent on Linux where `terminal-notifier` is absent

## [7.12.0] — 2026-06-19 — flow claude check: Claude Code environment health

### Added

- **`flow claude check` (C1–C6)** (`commands/claude.zsh`): new environment health command — `flow claude check` (alias: `flow claude doctor`) runs six checks and reports status with exit codes `0`=all pass, `1`=any ERROR, `2`=any WARN.
  - **C1 Settings parity** — `settings.json` `.env` keys vs zshrc exports; warns on missing or mismatched values; auto-fixable with `--fix`
  - **C2 Hook health** — `post-compact-reinject.sh` exists, is executable, and passes `shellcheck`; ERROR-level
  - **C3 Memory index drift** — `.md` file count vs `MEMORY.md` entry count per `~/.claude/projects/*/memory`
  - **C4 CLAUDE.md length** — warns when `~/.claude/CLAUDE.md` exceeds 100 lines (mirrors the `claude-md-length` rule)
  - **C5 Shell env parity** — reports `CLAUDE_AUTOCOMPACT_PCT_OVERRIDE` INFO-level (set or unset)
  - **C6 Output token limit** — warns when `CLAUDE_CODE_MAX_OUTPUT_TOKENS` unset or ≤ 8192; reads `settings.json` first (jq), falls back to zshrc grep; auto-fixable with `--fix`
- **`flow claude check --fix`**: repairs C1 (sync zshrc to `settings.json` env block) and C6 (append/update `CLAUDE_CODE_MAX_OUTPUT_TOKENS=32000`) without touching `settings.json`
- **Tutorial 49** (`docs/tutorials/49-flow-claude-check.md`): step-by-step guide with `--fix` workflow and all six checks documented
- **`docs/commands/claude.md`**: command reference with check table, exit codes, `--fix` behavior, and dependency notes
- **`docs/troubleshooting/CLAUDE-CODE-ENVIRONMENT.md`**: diagnostic guide using `flow claude check` to triage Claude Code environment issues

### Fixed

- **C3 ZSH glob `no matches found` on empty projects dir** (`commands/claude.zsh`): glob `"$memory_dir"/*/memory` fatal-errored when `projects/` existed but had no subdirs. Fixed with `(/N)` qualifier (directory-only + null-glob).
- **ZSH stdout leak in `flow claude check`** (`commands/claude.zsh`): `local var` inside a loop re-declares an already-local variable each iteration, causing ZSH to print the old value to stdout. Affected C1 (while-loop: `zshrc_val=32000` leaked) and C3 (for-loop: `file_count=N` leaked). Fixed by hoisting all loop-internal `local` declarations above the loop bodies.

## [7.11.0] — 2026-06-19 — at-dispatcher completions + atlas doctor fixes

### Added

- **`at` dispatcher tab completions** (`completions/_at`): new completions file, auto-discovered via the existing fpath entry in `flow.plugin.zsh`. Covers all subcommands (`session`, `inbox`, `trail`, `project`, `catch`, `crumb`, `stats`, `plan`, `park`, `unpark`, `focus`, `triage`, `dash`) plus flags (`--format`, `--count`, `--limit`, `--suggest`, `--json`).
- **`_at_help()` flag entries**: five new entries for atlas v0.9.3 flags — `session status --format json`, `inbox --count`, `trail --limit N`, `project list --count`, `project list --suggest`.
- **`at` man page flag docs** (`man/man1/at.1`): `.TP` entries for all four new flags with examples in the EXAMPLES section.

### Fixed

- **`flow doctor` reported "atlas connected" on a broken install** (`commands/doctor.zsh`): the check previously passed as soon as `command -v atlas` succeeded, even if the atlas binary had a broken shebang or failed interpreter. Now gated on `atlas config show` returning a non-empty response.
- **`flow doctor` called nonexistent `atlas config get backend`**: replaced with `atlas config show` + `.storage` parse (jq when available, anchored sed fallback).
- **`flow doctor` called nonexistent `atlas mcp status`**: `atlas-mcp` is a separate binary. Replaced with `command -v atlas-mcp`.
- **`_flow_validate_teaching_config` rejected valid `git.*` branch schema** (`lib/project-detector.zsh`): validator now accepts `git.draft_branch` / `git.production_branch` alongside `branches.draft` / `branches.production`.

### Documentation

- **Atlas CLI API Contract v1.1.0** (`docs/ATLAS-CONTRACT.md`): per-command `--format` matrix, `atlas config show` contract, v0.9.3 flag contracts (`--count`, `--suggest`, `--limit`, `--format=json`), and static regression guard `tests/test-doctor-atlas-calls.zsh`.
- `TEACH-CONFIG-SCHEMA.md` and `TEACHING-WORKFLOW.md` updated to document both accepted branch schema forms.

## [7.10.2] — 2026-06-18 — Documentation polish + dependency maintenance

### Documentation

- Clarified the flow-cli ↔ Atlas relationship in the agenda, capture, and daily-routine tutorials (what Atlas adds + links to the Atlas Integration Guide).
- Connected the planning tutorials into a continuous arc (capture → agenda → routine) and gathered them into a dedicated **Planning & Scheduling** documentation section.
- Rewrote the Agenda & Schedule tutorial with real command output and copy-paste real-world recipes; added real `today`/`week` renders to the Agenda & Schedule guide.
- Fixed the tutorials index count (now 47 tutorials) and completed the All Tutorials table.

### Dependencies

- Bump prettier 3.8.3 → 3.8.4 (dev).
- Bump actions/checkout 4 → 6 (CI).

## [7.10.1] — 2026-06-13 — Linux portability fixes + full-suite CI gate

### Fixed

- **Cache locking errored on Linux** (`lib/doctor-cache.zsh`,
  `lib/analysis-cache.zsh`): the `flock` path used bash-only high-fd
  redirection (`exec 201>`/`exec 200>`), which zsh parses as a command and
  fails with "command not found" on Linux (where `flock` exists). Switched to
  zsh's dynamic `exec {var}>` allocation. macOS was unaffected (no `flock` →
  mkdir fallback), so this only ever broke on Linux/CI.
- **Email cache never worked on Linux** (`lib/em-cache.zsh`): used macOS-only
  `stat -f %m`, so every entry's mtime read as 0 and looked expired. Added a
  portable `_em_cache_mtime` (GNU `stat -c %Y` first — it fails cleanly on
  macOS — then BSD `stat -f %m`).
- **`teaching_week` computed 0 on Linux** (`lib/teaching-utils.zsh`,
  `lib/dispatchers/teach-deploy-enhanced.zsh`): used macOS-only `date -j -f`.
  Added portable date helpers (BSD then GNU `date -d`).
- **`flow doctor --help-check` false-flagged `tm`** on machines without aiterm
  (`lib/help-compliance.zsh`): the `tm` dispatcher only loads its help when the
  `ait` CLI is present, so it's now checked only when `ait` is installed.

### Changed

- **CI now runs the full test suite on every PR.** Added a `full-suite` job to
  `.github/workflows/test.yml` running `./tests/run-all.sh` (the full 65-suite
  suite), parallel to the fast smoke job. It started non-blocking
  (`continue-on-error`); after soaking green on `dev` it is now a **required
  check on `main`** — a red suite blocks release to production.
- **`run-all.sh` skip semantics:** exit code **77** now counts a suite as
  _skipped_ (not failed) — used by suites that require an external tool/service
  (`atlas`, `ait`, `himalaya`, R, quarto, `claude`) absent on a hosted runner.
  Service-dependent suites skip/degrade cleanly; standalone-behavior suites pin
  `FLOW_ATLAS_ENABLED=no` so results are identical with or without atlas.

## [7.10.0] — 2026-06-13 — forward-looking schedule layer (`agenda` + dash UPCOMING)

### Added

- **`agenda` command** (`commands/agenda.zsh`) — a forward-looking view of dated
  activity across all projects: deadlines, exams, milestones, and recurring blocks.
  Buckets results into **OVERDUE / TODAY / THIS WEEK / LATER** with a calm empty
  state. Windows: default/`-w` (7d), `today` (0d), `-m` (30d), `--all` (uncapped +
  holidays), `--overdue` (overdue only). Category/type filters
  (`research`/`general`/`recurring`/`teach`/`dev`/`r`/`quarto`/`apps`) match the
  record **type** OR the project category. Aliases: `agt`/`agw`/`agm`.
- **Shared schedule engine** (`lib/schedule.zsh`) — pure-ZSH, no `yq`/atlas required.
  Parses an optional `## Schedule:` section in each project's `.STATUS`
  (`- <when> | <label> [| <type>]`, where `<when>` is an ISO date or `weekly:<dow>`),
  derives teaching dates from `.flow/teach-config.yml` when `yq` is present, expands
  `weekly:` recurrences into concrete dates (month/year-rollover safe), and emits
  normalized `date|label|type|project|recurrence|source` records. Opportunistically
  pushes to atlas (capability-probed, async, silent no-op when unsupported).
- **`dash` UPCOMING section** — surfaces in-window + overdue items after QUICK WINS;
  self-suppresses when nothing is scheduled.
- **`morning`/`today`/`week` enrichment** — dated blocks (next-7d + overdue,
  "Due today", "This week's deadlines" grouped by weekday) fed by the same engine.
- **Man pages** for `agenda`, `dash`, `morning`, `today`, `week`; `_agenda`
  completion; `docs/guides/AGENDA-SCHEDULE-GUIDE.md`.
- **Tests** — `test-schedule`, `test-agenda`, `test-cadence-agenda`, plus a dedicated
  `e2e-agenda` (19 behavioral tests) + `dogfood-agenda` (15 structural tests) pair.

### Fixed

- **`dash` aborted in non-TTY / captured-output contexts** — three
  `$(( cond ? 's' : '' ))` arithmetic-string ternaries in `_dash_right_now` were
  fatal in non-interactive shells, suppressing the dashboard before the UPCOMING
  section rendered. Replaced with the safe `$( (( cond )) && echo s )` idiom.
- **Schedule parser** — labels containing `|` are now preserved (sanitized to `/`)
  instead of being mis-split into the type field; the type is only taken from the
  last field when it is a known token.
- **Holiday filtering** routes through `_schedule_drop_holidays` (type-field match)
  instead of a substring `grep`, so labels mentioning "holiday" are no longer hidden.
- **Schedule cache key** now includes `FLOW_PROJECTS_ROOT`, preventing stale results
  when the project root changes within a session.

## [7.9.0] — 2026-06-05 — obs dispatcher removed + binary-precedence guard

### Removed

- **`obs` dispatcher** — flow-cli's `obs` shadowed the real Homebrew `obs` binary
  (obsidian-cli-ops) but required a `python/obs_cli.py` flow-cli never shipped, so a
  function-beats-binary lookup made the broken dispatcher win in every interactive
  shell. Deleted the dispatcher, its `man/man1/obs.1`, and its test, and scrubbed
  `obs` from all inventories. **15 → 14 dispatchers** (+ the `at` bridge). The
  canonical `obs` man page now lives in obsidian-cli-ops.

### Added

- **Binary-precedence guard** (`_flow_load_dispatcher` in `flow.plugin.zsh`) — after
  sourcing the dispatcher files, drops (`unfunction`) any newly-defined command that
  shadows an external `$PATH` binary, so a broken dispatcher can never again mask a
  working tool. Keys on the real defined function name (skips `_`-prefixed helpers;
  no filename convention). Escape hatches: `FLOW_INTENTIONAL_SHADOWS` (default
  `r mcp cc` — commands that legitimately shadow R / mcp / the C compiler) and
  `FLOW_FORCE_DISPATCHER_<NAME>=1`; set `FLOW_DEBUG` to see skip logs. New regression
  test `tests/test-dispatcher-binary-precedence.zsh` (18 checks).

### Fixed

- **Dogfood scholar-config check** — match the condensed CLAUDE.md format in the
  scholar-config assertion (#459).
- **CI Node 20 deprecation** — dropped the deprecated `cache-apt-pkgs-action` (which
  pulled in the Node 20 `actions/cache/restore`); replaced with a preinstall-aware
  `zsh` install guard (#457).

### Changed

- Dependency bumps: prettier 3.8.3, `actions/checkout` v6, lint-staged 17,
  `actions/create-github-app-token` v3; dropped unused eslint + eslint-config-prettier.

## [7.8.1] — 2026-06-04 — full man-page set + version-sync guard

### Added

- **Full man-page set for all 15 dispatchers + the `at` bridge** — `man/man1/`
  brought from a partial set frozen at flow-cli 3.0.0 up to v7.8.1. New pages:
  `cc`, `wt`, `tm`, `v`, `prompt`, `tok`, `sec`, `dots`, `teach`, `em`, `at` (1).
  `flow.1` SMART DISPATCHERS rebuilt to list all 15 dispatchers + `at`;
  `g`/`r`/`qu`/`mcp`/`obs` refreshed and de-drifted. `tok.1` documents
  `tok sync push/repos/gh`, `--no-sync`, and `FLOW_TOK_AUTOSYNC`.
- **Man-page version-sync CI guard** (`tests/test-manpage-version-sync.zsh`) —
  source-scan test (wired into `run-all.sh` + the CI workflow) that fails if any
  flow-cli man page's `.TH` version diverges from `FLOW_VERSION`, preventing the
  silent re-freeze that left the pages five releases stale. Scopes to `flow-cli`
  pages so vendored pages (`scribe.1`) are ignored. `release.sh` now auto-bumps
  the `.TH` lines, making the guard a backstop rather than the primary path. The
  same guard also enforces man-page **coverage**: every dispatcher (derived from
  the public command functions, aliases excluded) must have a `man/man1/<cmd>.1`,
  and no flow-cli page may be an orphan — so adding a dispatcher without its page
  (or removing one but leaving the page) fails CI.

## [7.8.0] — 2026-06-04 — token auto-sync + fzf terminal-hygiene

### Added

- **`tok sync` — auto-sync tokens to GitHub Actions secrets** (#452) — after
  `tok github`/`npm`/`pypi`, `tok rotate`, or `tok <name> --refresh`, fan a token
  out to mapped repo Actions secrets via `gh secret set` (stdin only — never
  argv). New `tok sync push <name>` and `tok sync repos <name>` (dry-run inspect);
  chezmoi-managed flat config `~/.config/flow/tok-sync.conf`; OIDC-flagged targets
  get a Trusted-Publishing recommendation instead of a push; confirm-once gate;
  `--no-sync` flag / `FLOW_TOK_AUTOSYNC=0` disable the auto-hook.
- **Regression guard `tests/test-terminal-hygiene-regression.zsh`** — source-scan
  test locking in the terminal-handoff fixes; rewritten to assert the shared
  `_flow_tty_handoff_cleanup` helper plus that all three fzf pickers call it after
  their picker, so a new uncleaned picker can't silently regress.

### Fixed

- **fzf→exec terminal corruption on `cc wt pick` / `ccy wt pick` / `work` + `ccy`**
  — the v7.7.1 cleanup lived only in `pick()`; the worktree picker
  (`_proj_pick_worktree_path`) and project picker (`_flow_pick_project`) still
  handed off to Claude with an uncleaned terminal, reintroducing the garbled-prompt
  corruption. Extracted `_flow_tty_handoff_cleanup` into `lib/core.zsh` (guards on
  `/dev/tty`, **not** stdout — these pickers are command-substituted, so a
  `[[ -t 1 ]]` guard would silently skip) and call it from all three pickers;
  refactored `pick()`'s inline block to use the shared helper.
- **`tok sync` shell completion** now offers `gh`/`push`/`repos` (was stale —
  listed only `github`).

---

## [7.7.1] — 2026-06-01 — terminal-handoff hygiene

### Fixed

- **`pick` corrupted the terminal on handoff to Claude Code (and any post-picker TUI)** — `pick` runs `fzf` (`--height` mode) as the project picker, then `cc`/`ccy`/`work` launch `claude` immediately after. fzf enables focus-reporting/mouse modes and probes the terminal; `pick` had no cleanup, so the next program inherited those modes plus fzf's stray terminal-query responses still sitting in the input buffer. Symptom: launching Claude Code via the flow-cli launchers showed random characters (`^[[I`, `^[P>|…`, `;22;52c`), couldn't type, and didn't recognize commands — every session, in any terminal (reproduced in both Ghostty and Apple Terminal; not tmux-related). Bare `command claude` was always clean, which isolated it to the launcher. Fix: after the `fzf` call in `commands/pick.zsh`, reset focus/mouse modes and drain pending input (guarded by `[[ -t 1 ]]`) before `pick` returns, so every launcher gets a clean terminal handoff.
- **iTerm2 shell integration leaked OSC 1337 sequences under non-iTerm2 terminals** — `zsh/.zshrc` sourced the iTerm2 shell integration (`~/.iterm2_shell_integration.zsh`) and the iterm2-context-switcher unconditionally. Under terminals like Ghostty these emit iTerm2-specific OSC 1337 escape sequences and prompt hooks that go unconsumed, adding to terminal noise. Both are now gated behind `[[ "$TERM_PROGRAM" == "iTerm.app" ]]` so they load only under real iTerm2.

---

## [7.7.0] — 2026-05-15 — doctor cache + zsh-scope hardening

### Added

- **`flow doctor` GitHub token validation cache** — Subsequent `flow doctor` invocations within 1 hour skip the GitHub `/user` API call (~5–8s saved per warm run). Fingerprint-based cache key (sha256 prefix of token) auto-invalidates on rotation.
- **`flow doctor --no-cache`** — Bypasses the cache and forces a fresh API validation. Useful when troubleshooting "why is my token broken?".
- **Regression test: `tests/test-readonly-scope-regression.zsh`** — Five-test guard preventing reintroduction of the bare-`readonly` zsh scope trap, including a functional proof that the bug still exists in current zsh.

### Fixed

- **doctor-cache silent write failures** — Module constants in `lib/doctor-cache.zsh` were declared with `readonly` instead of `typeset -gr`. When the lib was sourced from inside a function (e.g., a test harness `setup()`), zsh treated the `readonly` declarations as function-local; they vanished when the caller returned. The persistent load-guard then suppressed re-initialization. Symptom: `max_attempts=$((DOCTOR_CACHE_LOCK_TIMEOUT * 10))` evaluated to `0`, the lock-acquire loop ran zero iterations, and `_doctor_cache_set` failed with "Failed to acquire cache lock for writing." Production was unaffected (top-level sourcing keeps globals); only test harnesses surfaced the bug.
- **Preventive: same fix in `lib/analysis-cache.zsh` and `lib/macro-parser.zsh`** — Same pattern, not yet bitten in practice. Switched to `typeset -gr` (and `typeset -gar` for arrays).
- **`create_mock` save/restore destroyed originals** — `tests/test-framework.zsh` used `whence -f $fn | tail -n +2` to capture function bodies, but `tail -n +2` left the trailing `}` in the body. Wrapping it in a new `funcname() { ... }` template produced unbalanced braces and a silent eval parse error. The save failure cascaded: `reset_mocks` couldn't find the saved original, fell into the `unset -f $fn_name` branch, and **destroyed the real function**. Replaced eval-string round-tripping with zsh's `${functions[name]}` associative array — saves the body without surrounding braces and restores losslessly.

### Changed

- **Removed `CACHED_DOCTOR_VERBOSE` workaround** in `tests/test-doctor.zsh` — The doctor cache wired in the previous PR already deduplicates `doctor --verbose` calls via the disk-shared fingerprint cache. The setup-side cache became redundant. Side benefit: `test_doctor_v_flag` now actually exercises the `-v` alias instead of re-checking the cached `--verbose` output.

---

## [7.6.0] — 2026-02-27 — em --prompt + Scholar Config Sync

### Added

- **em --prompt flag** — Natural-language instructions for AI-drafted replies, sends, and forwards (`em reply 123 --prompt 'decline politely'`)
- **em --backend flag** — Per-command AI backend override (`--backend claude|gemini`)
- **em forward command** — Forward emails with optional AI body and `--prompt` support
- **Smart TTY detection** — Non-interactive contexts (Claude Code) auto-route to batch send path
- **Scholar Config Sync** — `--config` flag auto-appended to all Scholar commands when `.flow/teach-config.yml` exists
- **Config subcommands** — `teach config check`, `teach config diff`, `teach config show`, `teach config scaffold`
- **New teach wrappers** — `teach solution`, `teach sync`, `teach validate-r` (with shortcuts `sol`, `vr`)
- **Doctor config sync** — New section in `teach doctor` quick mode (5 categories now)
- **Stale config detection** — Warns when config changes since last Scholar run
- **Help guards** — `--help` flag support added to all 34 em subcommand functions

### Fixed

- **RETURN trap bug** — Replaced ZSH-incompatible `trap "..." RETURN` with `always` block in `_em_hml_reply`
- **Config arg duplication** — Fixed `_teach_build_command` config case passing args twice
- **Legacy path anchoring** — `teaching-style.local.md` path now anchored to `$FLOW_PROJECT_ROOT`

### Tests

- `test-em-prompt-flag.zsh` — 14 tests for --prompt/--backend flag parsing
- `test-em-help-guards.zsh` — Help guard coverage for all em subcommands
- `test-scholar-config-sync.zsh` — 13 unit tests for config injection
- `e2e-scholar-config-sync.zsh` — 28 end-to-end tests
- `dogfood-scholar-config-sync.zsh` — 41 structural checks
- Test suite: 53/53 passing (205 test files, 1 expected timeout)

### Documentation

- New: `docs/guides/SCHOLAR-INTEGRATION-GUIDE.md`
- Updated: QUICK-REFERENCE, MASTER-DISPATCHER-GUIDE, TEACHING-SYSTEM-ARCHITECTURE
- Updated: em help, completions, cookbook, refcard, architecture docs

---

## [7.5.0] — 2026-02-26 — em v2.0 Safety Gate

### Added

- **em v2.0: Two-phase safety gate** — `em send` and `em reply` require explicit `--confirm`, with preview before sending
- **em v2.0: ICS calendar integration** — `em calendar <ID>` parses ICS attachments, adds to Apple Calendar
- **em v2.0: IMAP watch** — `em watch start|stop|status|log` for real-time inbox monitoring
- **em v2.0: Folder CRUD** — `em create-folder`, `em delete-folder` for mailbox management
- **em v2.0: Enhanced attachments** — `em attach list <ID>`, get-by-filename support

### Fixed

- **Macro parser** — Supports both `{=tex}` and `{=latex}` Quarto raw block formats
- **Concept graph builder** — Handles simple YAML format in addition to array-of-objects
- **8 integration test suites** — Variable shadowing, stale paths, format mismatches

### Security

- Safe config parser, jq injection prevention, terminal-notifier sanitization
- Message ID validation, folder name sanitization, AI extra args validation

---

## [7.4.2] — 2026-02-22 — Atlas Integration + Homebrew Cleanup

### Added

- **Atlas bridge (`at`)** — Enhanced bridge with styled help, 10 warm-path commands, 4 ZSH fallbacks
- **Atlas API contract** — Formal interface spec (`docs/ATLAS-CONTRACT.md`)
- **77 new tests** — Contract (18), e2e (30), dogfood (29) for Atlas bridge
- **CI version guard**: new workflow blocks releases when FLOW_VERSION mismatches tag

### Fixed

- **Help browser** — All 15 dispatchers + at in regex and commands (was 8)
- **Help compliance** — Added missing `em` dispatcher to checker
- **Dispatcher counts** — "12 dispatchers" → "15 dispatchers" across docs/tests
- **Homebrew formula**: selective install — reduce 74MB Cellar to ~4MB
- **Repo cleanup**: delete 62 stale root-level files

### Documentation

- New: `docs/commands/at.md`, `docs/guides/ATLAS-INTEGRATION-GUIDE.md`
- Updated: QUICK-REFERENCE, MASTER-DISPATCHER-GUIDE, MASTER-ARCHITECTURE, README, CLAUDE.md, CONTRIBUTING, doctor, mkdocs.yml

---

## [v7.6.0] — 2026-02-27 — em --prompt + Scholar Config Sync

### Added

- **`em --prompt` flag** — Natural-language instructions for AI-drafted replies, sends, and forwards (`em reply 123 --prompt 'decline politely'`)
- **`em --backend` flag** — Per-command AI backend override (`--backend claude|gemini`)
- **`em forward` command** — Forward emails with optional AI body and `--prompt` support
- **Smart TTY detection** — Non-interactive contexts (Claude Code) auto-route to batch send path
- **Scholar Config Sync** — `--config` flag auto-appended to all Scholar commands when `.flow/teach-config.yml` exists
- **Config subcommands** — `teach config check`, `teach config diff`, `teach config show`, `teach config scaffold`
- **New teach wrappers** — `teach solution`, `teach sync`, `teach validate-r` (with shortcuts `sol`, `vr`)
- **Doctor config sync** — New section in `teach doctor` quick mode (5 categories now)
- **Stale config detection** — Warns when config changes since last Scholar run
- **Help guards** — `--help` flag support added to all 34 em subcommand functions

### Fixed

- **RETURN trap bug** — Replaced ZSH-incompatible `trap "..." RETURN` with `always` block in `_em_hml_reply`
- **Config arg duplication** — Fixed `_teach_build_command` config case passing args twice
- **Legacy path anchoring** — `teaching-style.local.md` path now anchored to `$FLOW_PROJECT_ROOT`

### Tests

- `test-em-prompt-flag.zsh` — 14 tests for --prompt/--backend flag parsing
- `test-em-help-guards.zsh` — Help guard coverage for all em subcommands
- `test-scholar-config-sync.zsh` — 13 unit tests for config injection
- `e2e-scholar-config-sync.zsh` — 28 end-to-end tests
- `dogfood-scholar-config-sync.zsh` — 41 structural checks
- Test suite: 53/53 passing (205 test files, 1 expected timeout)

### Documentation

- New: `docs/guides/SCHOLAR-INTEGRATION-GUIDE.md`
- Updated: QUICK-REFERENCE, MASTER-DISPATCHER-GUIDE, TEACHING-SYSTEM-ARCHITECTURE
- Updated: em help, completions, cookbook, refcard, architecture docs

---

## [v7.5.0] — 2026-02-27 — em v2.0: Safety Gate, Calendar & Watch

### Breaking Changes

- **`em send` and `em reply` now show a preview before sending.** The confirmation prompt changed
  from `[y/N]` to `[y/N/e]` where `e` re-opens `$EDITOR` for last-minute edits. Use `--force`
  (or `--yes`) to bypass the gate and send immediately.

### Added

- **Two-phase safety gate** (`_em_safety_gate`) — full email preview before every send/reply
- **`em create-folder <name>`** (`em cf`) — create IMAP mail folders; name is validated/sanitized
- **`em delete-folder <name>`** (`em df`) — delete folder with type-to-confirm gate (permanent)
- **`em attach list <ID>`** — show attachment table (filename, MIME type, size)
- **`em attach get <ID> <file> [dir]`** — download a specific named attachment
- **`em calendar <ID>`** (`em cal`) — parse ICS attachment, display event card, optionally add to Apple Calendar
- **`em watch start|stop|status|log`** (`em w`) — IMAP IDLE background watcher with desktop notifications [experimental]
- **himalaya version detection** — `_em_hml_version`, `_em_hml_version_gte`, `_em_require_version` for progressive enhancement
- **Message ID validation** — `_em_validate_msg_id` rejects metacharacters before passing to himalaya
- **Folder name sanitization** — `_em_validate_folder_name` rejects IMAP-unsafe characters
- **Draft lifecycle helpers** — `_em_compose_draft`, `_em_draft_cleanup` for secure temp-file management

### Security

- **Fix: jq string interpolation** — all `--arg`/`--argjson` usage replaces inline `$var` interpolation (injection prevention)
- **Fix: Config file `source`** — `_em_load_config` now uses a safe key-value parser; config files are never `source`d
- **Fix: AppleScript injection** — all string values escaped through `_em_ics_create_event` before osascript
- **Fix: Body injection in reply** — reply body is written to temp file, not passed as shell argument
- **Fix: Predictable temp files** — all temp file paths replaced with `mktemp` throughout
- **Fix: terminal-notifier subjects** — notification title is now static ("New Email"); message body is truncated
- **Fix: AI extra args** — `_em_ai_validate_extra_args` checks against an allowlist before use

### Added (previously Unreleased)

- **`em` organize commands** — 7 new subcommands for email management:
  - `em star` / `em flag` — toggle starred (Flagged) status
  - `em starred` — list all starred emails in a folder
  - `em move` / `em mv` — move email to folder (with fzf picker or explicit)
  - `em thread` / `em th` — show conversation thread with chronological view
  - `em snooze` / `em snz` — snooze email for later (2h, 3d, 1w, monday, tomorrow)
  - `em snoozed` — list snoozed emails with READY/pending status
  - `em digest` / `em dg` — daily/weekly email digest with AI grouping or fallback
- **`em pick` keybinds** — Ctrl-F (star), Ctrl-M (move) in fzf email picker
- **`em` manage commands** — 7 new subcommands for email lifecycle:
  - `em delete` / `em del` — delete email (move to Trash), with `--pick` interactive mode and `--purge` permanent delete
  - `em move` / `em mv` — move email to folder (with fzf picker)
  - `em restore` — restore email from Trash to INBOX
  - `em flag` / `em unflag` — star/unstar for follow-up
  - `em todo` / `em td` — AI-powered todo extraction from email
  - `em event` / `em ev` — create calendar event from email
- **`em pick` multi-select** — Tab to select multiple emails, action menu (Delete/Move/Flag/Catch) on multi-Enter, new keybinds: Ctrl-O (todo), Ctrl-E (event)
- **10 new tutorials** (35-44) — em CLI, em delete actions, mcp, r, qu, v/vibe, obs, g, ADHD daily routine, quick capture

### Changed

- **Inbox indicators redesigned** — `•` for unread (was `*`), `★` for starred, `+` for attachment. Compact layout packs indicators without gaps (`•★+`)
- **`dot` dispatcher split** into three focused commands: `dots` (dotfile management), `sec` (secret management), `tok` (token management). All subcommands remain the same under their new parent dispatcher.

---

## [7.0.0] - 2026-02-11

### Added

- **`em` email dispatcher** — 13th smart dispatcher wrapping himalaya CLI (PR #375, issue #331)
  - 18 subcommands: `inbox`, `read`, `send`, `reply`, `find`, `pick`, `dash`, `unread`, `classify`, `summarize`, `respond`, `html`, `attach`, `folders`, `cache`, `doctor`, `help`
  - **AI layer** — classify (9 categories), summarize, draft replies via `claude`/`gemini` backends
  - **fzf picker** — interactive email browser with preview, keybinds (Ctrl-R reply, Ctrl-S summarize, Ctrl-A archive)
  - **Smart rendering** — 4-tier detection chain (HTML→Markdown→plain→fallback) via w3m/glow/bat
  - **TTL-based caching** — summaries/classifications (24h), drafts (1h), unread (60s), LRU eviction
  - **himalaya adapter** — isolates all CLI specifics in `em-himalaya.zsh` for upstream resilience
  - **Safety gates** — explicit `[y/N]` confirmation before any email send/reply
  - **`em doctor`** — 8 dependency checks (himalaya, fzf, bat, w3m, glow, jq, AI backend)
  - **`em respond`** — batch AI triage: classify inbox, draft replies for actionable emails, review/send
  - **`em read --md`** — clean Markdown output via pandoc
  - Server-side IMAP SEARCH in `em find` with client-side fallback
  - Background cache warming gated behind `FLOW_EMAIL_CACHE_WARM=true` config
  - `--help` flag handling in all subcommand parsers
- **ZSH completions** — `completions/_em` for all 18 subcommands
- **Documentation** — guide (1,593 lines), tutorial (1,667 lines), refcard (686 lines), himalaya setup guide (337 lines)
- **Tests** — 86 unit tests, 118 dogfood tests, E2E test suite (mocked + live himalaya)

### Changed

- **Dispatcher count** — 12 → 13 (architecture diagram, CLAUDE.md, reference docs)
- **Email nav** — restructured with CLI/Editor subsections for future nvim-himalaya integration
- **`flow.plugin.zsh`** — sources 5 new em modules (dispatcher, helpers, AI, cache, render, adapter)

- **`teach map`** — unified ecosystem discovery command (v6.6.0)
  - Shows all teaching commands across flow-cli, Scholar, and Craft
  - Commands grouped by workflow phase (setup, content, validation, deployment, tracking)
  - Tool detection: dims commands from uninstalled tools with install hints
  - `_teach_map_detect_tools()` extracted for reuse by future `teach check`
  - 69 new tests (20 unit + 18 e2e + 31 dogfooding)
  - `teach help` footer updated with "See also: teach map"

---

## [6.5.0] - 2026-02-08

### Added

- **Teach Doctor v2** — two-mode health check architecture (PR #360)
  - Quick mode (default, < 3s): CLI deps, R + renv, config, git (4 categories)
  - Full mode (`--full`): all 11 categories including per-package R checks, quarto ext, scholar, hooks, cache, macros, style
  - Health indicator (green/yellow/red dot) on `teach` startup from `.flow/doctor-status.json`
  - `--fix` flag with interactive renv vs system install choice for R packages
  - `--ci` flag for CI/CD: no color, key=value output, exit 1 on failure
  - `--json` flag for structured output
  - `--verbose` flag for detailed check information
  - `--brief` flag for summary-only output
  - Batch R package check (single `R --quiet --slave` call instead of N individual)
  - renv-aware: detects renv activation, reports package count from lockfile
- **Macro registry rename** — `cache.yml` → `registry.yml` with backwards compatibility
- **New test suites** — teach-doctor-unit (86 tests), e2e-teach-doctor-v2 (33 tests), dogfood-teach-doctor-v2 (43 tests)
- **New tutorial** — `docs/tutorials/32-teach-doctor.md` (Doctor v2 walkthrough)
- **New refcard** — `docs/reference/REFCARD-DOCTOR.md` (Doctor quick reference)
- **Demo course fixtures** — renv.lock, renv/activate.R, quarto lightbox extension for full doctor E2E coverage

### Fixed

- Standardized `teach analyze --help` to match help compliance conventions
- Standardized `teach deploy --help` to match help compliance conventions
- Spinner cleanup trap on unexpected exit (INT/TERM)
- Health indicator no longer auto-refreshes (removed latency from `teach` subcommands)
- Doc count consistency: "10 categories" → "11 categories" across all docs

### Changed

- Optimized CLAUDE.md for context efficiency (1212 to 287 lines)
- Test suite: 40/40 → 42/42 passing (2 new suites)

---

## [6.4.1] - 2026-02-04

### Added

- Deploy step progress bar with 5-step numbered display `[1/5]..[5/5]` in direct merge mode
- `_deploy_step()` helper with done/active/fail state icons
- Deployment summary box (Unicode) showing mode, files changed, duration, commit hash, URL
- `_deploy_summary_box()` helper for both direct merge and PR deploy modes
- New exports: `DEPLOY_FILE_COUNT`, `DEPLOY_INSERTIONS`, `DEPLOY_DELETIONS`, `DEPLOY_SHORT_HASH`
- 20 new tests (14 unit + 6 E2E) for progress bar and summary box

### Fixed

- Suppressed git checkout stdout noise during deploy steps (`>/dev/null 2>&1`)
- Added numeric guards to status dashboard arithmetic comparisons

---

## [6.4.0] - 2026-02-03

### Added

- **Teach Deploy v2** with direct merge mode (`--direct`/`-d`) for 8-15s deploys vs 45-90s PR workflow
- Smart commit messages auto-generated from changed file categories (content, config, style, data, deploy)
- Deploy history tracking in append-only `.flow/deploy-history.yml` with `teach deploy --history [N]`
- Forward rollback via `git revert` with `teach deploy --rollback [N]`
- Dry-run preview mode (`--dry-run`/`--preview`) for both direct merge and PR modes
- CI mode (`--ci`) with auto-detection from TTY and 18 CI guards on all interactive prompts
- Shared preflight checks extracted to `_deploy_preflight_checks()` with exported `DEPLOY_*` variables
- `.STATUS` auto-updates after deployment with deploy count, teaching week, and last deploy timestamp
- `lib/deploy-history-helpers.zsh` (185 lines) with 4 functions (append, list, get, count)
- `lib/deploy-rollback-helpers.zsh` (214 lines) with 2 functions (rollback, perform_rollback)
- 101 new tests (50 unit + 22 integration + 29 E2E) for deploy v2

### Removed

- Legacy `_teach_deploy()` (~313 lines) and `_teach_deploy_help()` (~85 lines) from teach-dispatcher.zsh

---

## [6.3.0] - 2026-02-03

### Added

- Teaching style consolidation: read `teaching_style:` and `command_overrides:` from `.flow/teach-config.yml`
- `lib/teach-style-helpers.zsh` with 4 helper functions for style resolution
- `teach style` / `teach style show` to display current teaching style config
- `teach style check` to validate teaching style configuration
- `teach doctor` "Teaching Style" section reporting source and config status
- Help compliance system: 9-rule automated validator (`flow doctor --help-check`) for all 12 dispatchers
- `lib/help-compliance.zsh` reusable compliance engine

### Changed

- All 12 dispatchers brought to full help compliance (box header, MOST COMMON, QUICK EXAMPLES, TIP, See Also)
- Color fallback pattern standardized to global `if [[ -z "$_C_BOLD" ]]` block
- `teach help` expanded with 26-alias shortcuts table and workflow examples

### Fixed

- cc-dispatcher scope bug in tests
- obs-dispatcher stale assertions in tests
- e2e-dot-safety sandbox guard

---

## [6.2.1] - 2026-02-02

### Added

- Help compliance checker: 9-rule automated validator for all 12 dispatcher help functions
- `flow doctor --help-check` validates against CONVENTIONS.md standards
- 356 new tests (14 core + 342 dogfooding suite with negative tests)

### Changed

- All 12 dispatchers standardized to full help compliance
- `mkdocs.yml`: removed deprecated `tags_file` option (Material 9.6+)
- `doctor --help-check` header migrated from `FLOW_COLORS[]` to `_C_*`

---

## [6.2.0] - 2026-02-02

### Added

- Website reorganization: reduced top-level navigation from 14 to 7 sections
- 11 new teaching docs (6 REFCARDs, 3 Guides, 2 Tutorials)
- Section landing pages with grid cards
- MkDocs Material tags plugin with 14 topic tags across ~39 pages
- Tags index page at `/tags/`
- Index page redesign with ADHD-friendly visual hierarchy
- Bidirectional cross-references added to 6 existing tutorials

### Fixed

- Resolved all 28 MkDocs build warnings (broken links, orphaned files)
- `pymdownx.emoji` extension for grid card rendering
- `attr_list` spacing fix for emoji rendering

### Removed

- 7 orphaned documentation files cleaned up

---

## [6.1.0] - 2026-02-01

### Added

- `teach validate --lint` Quarto-aware structural lint checking (pure ZSH, 340 lines, zero deps)
- 4 lint rules: `LINT_CODE_LANG_TAG`, `LINT_DIV_BALANCE`, `LINT_CALLOUT_VALID`, `LINT_HEADING_HIERARCHY`
- `--quick-checks` flag for Phase 1 rules only
- Custom validator plugin API integration
- Pre-commit hook integration (warn-only mode, never blocks commits)
- 41 tests (28 automated passing = 93.3%)
- ~5,600 lines of documentation (REFCARD, guide, tutorial, workflow, summary)

### Changed

- Removed emoji duplication in lint error messages
- Improved whitespace handling for tabs after backticks
- Enhanced regex portability for ZSH version compatibility

---

## [6.0.0] - 2026-01-31

### Added

- Preview-before-add (`dot add`) with file analysis, large file warnings, and auto-ignore suggestions
- Ignore pattern management (`dot ignore`) with add/list/remove/edit and deduplication
- Repository size analysis (`dot size`) with health indicators and cleanup suggestions
- Enhanced health checks (`flow doctor --dot`) with 9 comprehensive chezmoi validation checks
- Cross-platform support via `lib/platform-helpers.zsh` (BSD/GNU `find` and `du` wrappers)
- 170+ tests across 5 suites for safety features
- ~1,950 lines of documentation (user guide, refcard, architecture, API reference)

### Changed

- `dot add` now includes safety preview before adding to chezmoi
- `flow doctor` enhanced with `--dot` flag for chezmoi-only checks

---

## [5.23.0] - 2026-01-29

### Added

- `teach prompt` command with 3-tier resolution (Course > User > Plugin)
- `teach prompt list/show/edit/validate/export` subcommands
- Scholar auto-resolve: prompts automatically injected for every Scholar call
- VHS tape validation script (`scripts/validate-vhs-tapes.sh`)
- VHS tape style guide with standard templates and best practices
- 107 tests (62 unit + 33 E2E + 12 interactive)

### Changed

- Standardized font sizes to 18px across 21 teaching GIFs
- Fixed 133 ZSH syntax errors in 9 VHS tapes
- Optimized GIF file sizes (10.9% reduction: 2.48MB to 2.21MB)

---

## [5.22.1] - 2026-01-29

### Added

- `flow <dispatcher>` unified namespace for all 12 dispatchers
- `teach help` system brought to 100% CONVENTIONS.md compliance
- `teach plan` CRUD command for lesson plan weeks in `.flow/lesson-plans.yml`
- Auto-populate topics from `teach-config.yml`, sorted insertion, gap detection

### Fixed

- Stale test path in `automated-tests.sh` for archived `DISPATCHER-REFERENCE.md`

### Removed

- Dead code `_teach_lecture_from_plan()` and unused `--from-plan` flag

---

## [5.22.0] - 2026-01-29

_Tag exists but no separate release notes. Changes folded into v5.22.1._

---

## [5.21.0] - 2026-01-28

### Added

- `teach macros` command (list, sync, export) for LaTeX macro management
- 3 source format parsers (QMD, MathJax HTML, LaTeX) with 6 macro categories
- `latex_macros` config section in `teach-config.yml` schema
- `teach doctor` macro health section (source files, cache sync, unused detection)
- `teach templates` command (list, new, validate, sync) with 4 template types and 15 defaults
- `teach migrate-config` command for extracting lesson plans to separate YAML
- `teach init --with-templates` for course initialization with templates
- 54 macro parser tests + 560 template tests + 28 migration tests

### Fixed

- Token age calculation bug: `_dot_token_age_days()` now searches correct `icmt` Keychain field

---

## [5.20.0] - 2026-01-28

_Tag exists but no separate release notes. Changes folded into v5.21.0._

---

## [5.19.1] - 2026-01-27

### Fixed

- Line continuation syntax breaking `security add-generic-password` command
- User mismatch check skipped when old token was expired ("unknown")
- Token name mismatch during rotation (wizard now pre-fills name)
- Revocation message shows helpful guidance when old token user is unknown
- Password leakage prevention: suppress debug output in `dot secret list`

### Added

- Enhanced `dot secret list` with box format, type detection icons, and expiration status
- Backup token management with separate display section and cleanup commands
- 55 new tests (14 bug fix + 41 secret list)

---

## [5.19.0] - 2026-01-25

### Added

- Backend abstraction for secret storage: keychain/bitwarden/both via `FLOW_SECRET_BACKEND`
- Conditional Bitwarden dependency (only required when backend needs it)
- 67 tests (20 unit + 47 automated) for backend modes

### Changed

- Default storage backend changed from dual (Keychain + Bitwarden) to Keychain-only
- Faster token operations: no Bitwarden unlock prompt, no cloud sync overhead

---

## [5.18.0] - 2026-01-24

### Added

- Claude Code environment troubleshooting guide

### Fixed

- Tutorial auto-launch bug: fixed source detection using `ZSH_EVAL_CONTEXT`
- Fixed path resolution in dot dispatcher using `$FLOW_PLUGIN_DIR`
- Fixed 4 broken links in `docs/index.md`

---

## [5.17.0] - 2026-01-23

### Added

- Isolated token checks (`doctor --dot`, `--dot=TOKEN`, `--fix-token`)
- Smart caching system with 5-min TTL, 85% hit rate, 80% API reduction
- ADHD-friendly category menu with visual hierarchy and time estimates
- Verbosity control (`--quiet`/`--normal`/`--verbose`)
- Integration across 9 dispatchers (g push/pull, dash, work, finish, doctor)
- Cache manager: `lib/doctor-cache.zsh` (797 lines, 13 functions)
- 54 tests (30 unit + 22 E2E + 2 cache)

### Changed

- Token checks 20x faster (3s vs 60s) with smart caching

---

## [5.16.0] - 2026-01-22

### Added

- Intelligent content analysis (`teach analyze`) with full concept graph system (Phases 0-5)
- AI analysis integration: Bloom's taxonomy, cognitive load, teaching time estimates
- Slide optimization with break suggestions, key concepts, time estimates
- Batch analysis with parallel processing and SHA-256 caching
- 7 new library files (~6,800 lines) for concept extraction, analysis, and reporting
- Plugin optimization: self-protecting load guards, display layer extraction
- Documentation debt remediation: 348 functions documented (8.6% to 49.4% coverage)
- E2E test suite (29 tests) and interactive dog feeding test (10 gamified tasks)
- Demo course fixture (STAT-101, 11 concepts, 5 weeks) for testing
- 362+ tests for teach analyze (100% passing)

### Fixed

- `wt` dispatcher passthrough for lock/unlock/repair commands
- Test runner timeouts: 30s timeout mechanism prevents infinite hangs

---

## [5.15.1] - 2026-01-21

### Added

- System architecture documentation with 6 Mermaid diagrams
- V dispatcher reference documentation
- Core API reference (47 functions, 1,661 lines)
- Documentation coverage metrics report

---

## [5.15.0] - 2026-01-20

### Added

- Comprehensive help system: 18 help functions for all teach commands
- Progressive disclosure pattern: Quick Start, Options, Examples, Tips, See Also
- Help system guide (800 lines) and quick reference card (450 lines)
- 77 tests (100% passing)

---

## [5.14.0] - 2026-01-18

### Added

- Teaching Workflow v3.0: complete overhaul with 10 tasks across 3 waves
- `teach doctor` health check with dependency validation and `--fix` mode
- Automated backup system with timestamped snapshots and retention policies
- Enhanced `teach status` with deployment status, backup summary, course info
- Enhanced `teach deploy` with preview changes before PR creation
- Scholar integration: template selection, lesson plan auto-loading
- Reimplemented `teach init` with `--config`, `--github` flags
- 6 tutorial GIFs (5.7MB optimized) and 73 new tests

### Removed

- Standalone `teach-init` command (fully integrated into teach dispatcher)

---

## [5.12.0] - 2026-01-17

### Added

- Smart post-generation workflow: 3-option interactive menu after content generation
- `teach deploy` for draft-to-production deployment with pre-flight validation
- Git-aware `teach status` showing uncommitted teaching files
- Teaching mode (`workflow.teaching_mode`) for auto-commit after generation
- Enhanced `teach init` with complete git repo setup and teaching-specific .gitignore
- `lib/git-helpers.zsh` (311 lines, 20+ reusable git helper functions)
- 12 tests (100% passing)

---

## [5.11.0] - 2026-01-16

### Added

- 4 nvim/LazyVim tutorials: Quick Start, Vim Motions, LazyVim Basics, LazyVim Showcase
- Nvim quick reference card (411 lines, 1-page printable)
- ~2,900 lines of nvim documentation, 70-minute progressive learning path

---

## [5.10.0] - 2026-01-15

### Added

- macOS Keychain secret management (`dot secret add/get/list/delete`) with Touch ID
- Sub-50ms secret access vs 2-5s for Bitwarden

### Fixed

- `cc wt pick` PATH corruption from ZSH parameter expansion in while-read loops
- `cc wt pick` session status matching with emoji-prefixed values
- `cc wt pick` now scans `~/.git-worktrees/` globally instead of repo-scoped
- `dot unlock` stderr contamination from `bw unlock --raw 2>&1`
- PATH corruption in `work`/`hop` commands from ZSH `path` variable collision

---

## [5.3.0] - 2026-01-11

### Added

- Pick command test suite (39 tests) and CC dispatcher test suite (37 tests)
- Testing guide (710 lines) with patterns, mock setup, debugging strategies
- ADHD-friendly onboarding docs: troubleshooting, choose-your-path, quick reference card
- Branch workflow documentation (295 lines)
- Teaching workflow and project cache specs
- 76+ tests total across 8 suites (100% passing)

---

## [4.9.2] - 2026-01-06

### Fixed

- Help browser preview pane "command not found" errors in fzf isolated subshell
- Missing `ccy` alias in `flow alias cc` reference command

---

## [4.9.1] - 2026-01-06

_Bug fixes only. See v4.9.2._

---

## [4.8.1] - 2026-01-01

_Patch release. Changes folded into v4.8.0 notes._

---

## [4.8.0] - 2026-01-01

### Added

- Unified "mode first" pattern for CC dispatcher (`cc yolo wt <branch>`, `cc plan wt pick`)
- `ccy` alias for `cc yolo`
- Worktree workflow guide (650 lines)

### Changed

- CC dispatcher refactored with `_cc_dispatch_with_mode()` central dispatcher

---

## [4.7.0] - 2025-12-31

### Added

- iCloud remote sync (`flow sync remote init/disable`)
- Quarto Workflow Phase 2: profile management, parallel rendering (3-10x speedup), custom validators, advanced caching, performance monitoring
- 322 Phase 2 tests (100% passing)

### Fixed

- `pick` command "bad math expression" crash from non-numeric `wc` output

---

## [4.6.0] - 2025-12-31

### Added

- Quarto Workflow Phase 1 (Weeks 1-8): hooks, validation, cache, doctor, deploy, backup, status
- `teach validate` with YAML/syntax/render modes and watch mode
- `teach cache` interactive TUI for freeze cache management
- `teach doctor` comprehensive health validation (6 check categories)
- `teach deploy` with index management, dependency tracking, partial deployment
- `teach backup` with retention policies and archive management
- Enhanced `teach status` 6-section dashboard
- 296 tests (275 unit + 21 integration, 99.3% pass rate)

### Fixed

- Missing `_teach_dispatcher_help()` function
- Index link manipulation (3 broken functions)
- Dependency scanning macOS compatibility (`grep -oP` replaced with ZSH native regex)

---

## [4.5.0] - [4.5.5] - 2025-12-31

_Incremental pick command and worktree improvements. Frecency sorting, session indicators, worktree-aware pick._

---

## [2.0.0-beta.1] - 2025-12-24

### Added

- Enhanced status command with worklog integration and ASCII visualizations
- Interactive TUI dashboard with real-time refresh and keyboard shortcuts
- Advanced project scanning with in-memory caching (10x+ speedup)
- 4 ADHD-friendly tutorials (4,562 lines)
- Troubleshooting guide (691 lines)
- 270 new tests (559 total, 100% passing)

---

## [2.0.0-alpha.1] - 2025-12-22

### Added

- Help system: 20+ functions with `--help` flag support
- MkDocs documentation site (63 pages, 9 sections) at data-wise.github.io/flow-cli
- Architecture documentation (6,200+ lines across 11 files)
- Tutorial validation and link checker scripts
- Contributing guide (290 lines)

### Changed

- Alias system redesigned: 179 to 28 essential aliases (84% reduction)
- Project renamed from zsh-configuration to flow-cli

### Removed

- 151 low-frequency aliases (documented replacements provided)
- Desktop app (Electron code archived)

---

## [1.0.0] - 2025-12-14

### Added

- Initial stable release with 179 custom aliases
- ADHD-friendly workflow system with visual categorization
- R package development (50+ aliases), Git integration, Quarto processing
- Claude Code automation, file operations shortcuts, workflow tracking

---

_Releases prior to v1.0.0 predate this changelog._

[Unreleased]: https://github.com/Data-Wise/flow-cli/compare/v6.4.1...HEAD
[6.4.1]: https://github.com/Data-Wise/flow-cli/compare/v6.4.0...v6.4.1
[6.4.0]: https://github.com/Data-Wise/flow-cli/compare/v6.3.0...v6.4.0
[6.3.0]: https://github.com/Data-Wise/flow-cli/compare/v6.2.1...v6.3.0
[6.2.1]: https://github.com/Data-Wise/flow-cli/compare/v6.2.0...v6.2.1
[6.2.0]: https://github.com/Data-Wise/flow-cli/compare/v6.1.0...v6.2.0
[6.1.0]: https://github.com/Data-Wise/flow-cli/compare/v6.0.0...v6.1.0
[6.0.0]: https://github.com/Data-Wise/flow-cli/compare/v5.23.0...v6.0.0
[5.23.0]: https://github.com/Data-Wise/flow-cli/compare/v5.22.1...v5.23.0
[5.22.1]: https://github.com/Data-Wise/flow-cli/compare/v5.22.0...v5.22.1
[5.22.0]: https://github.com/Data-Wise/flow-cli/compare/v5.21.0...v5.22.0
[5.21.0]: https://github.com/Data-Wise/flow-cli/compare/v5.20.0...v5.21.0
[5.20.0]: https://github.com/Data-Wise/flow-cli/compare/v5.19.1...v5.20.0
[5.19.1]: https://github.com/Data-Wise/flow-cli/compare/v5.19.0...v5.19.1
[5.19.0]: https://github.com/Data-Wise/flow-cli/compare/v5.18.0...v5.19.0
[5.18.0]: https://github.com/Data-Wise/flow-cli/compare/v5.17.0...v5.18.0
[5.17.0]: https://github.com/Data-Wise/flow-cli/compare/v5.16.0...v5.17.0
[5.16.0]: https://github.com/Data-Wise/flow-cli/compare/v5.15.1...v5.16.0
[5.15.1]: https://github.com/Data-Wise/flow-cli/compare/v5.15.0...v5.15.1
[5.15.0]: https://github.com/Data-Wise/flow-cli/compare/v5.14.0...v5.15.0
[5.14.0]: https://github.com/Data-Wise/flow-cli/compare/v5.12.0...v5.14.0
[5.12.0]: https://github.com/Data-Wise/flow-cli/compare/v5.11.0...v5.12.0
[5.11.0]: https://github.com/Data-Wise/flow-cli/compare/v5.10.0...v5.11.0
[5.10.0]: https://github.com/Data-Wise/flow-cli/compare/v5.3.0...v5.10.0
[5.3.0]: https://github.com/Data-Wise/flow-cli/compare/v4.9.2...v5.3.0
[4.9.2]: https://github.com/Data-Wise/flow-cli/compare/v4.9.1...v4.9.2
[4.9.1]: https://github.com/Data-Wise/flow-cli/compare/v4.8.1...v4.9.1
[4.8.1]: https://github.com/Data-Wise/flow-cli/compare/v4.8.0...v4.8.1
[4.8.0]: https://github.com/Data-Wise/flow-cli/compare/v4.7.0...v4.8.0
[4.7.0]: https://github.com/Data-Wise/flow-cli/compare/v4.6.5...v4.7.0
[4.6.0]: https://github.com/Data-Wise/flow-cli/compare/v4.5.5...v4.6.0
[2.0.0-beta.1]: https://github.com/Data-Wise/flow-cli/compare/v2.0.0-alpha.1...v2.0.0-beta.1
[2.0.0-alpha.1]: https://github.com/Data-Wise/flow-cli/compare/v1.0.0...v2.0.0-alpha.1
[1.0.0]: https://github.com/Data-Wise/flow-cli/releases/tag/v1.0.0
