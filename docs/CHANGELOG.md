# Changelog

All notable changes to flow-cli are documented here.

The format follows [Keep a Changelog](https://keepachangelog.com/), and this project adheres to [Semantic Versioning](https://semver.org/).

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
  *interactive* shell, where aliases are live and expand at parse time. On a machine with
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
  mode two preflight conditions aborted the run *before the plan could render*: "production has new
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

- **`_flow_claude_fix_c1` sed portability** (`commands/claude.zsh`): replaced `sed -i ''` (BSD-only) with portable temp-file approach for GNU sed compatibility on Linux CI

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
  *skipped* (not failed) — used by suites that require an external tool/service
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
  same guard also enforces man-page **coverage**: every dispatcher must have a
  `man/man1/<cmd>.1`, and no flow-cli page may be an orphan.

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

## [7.5.0] - 2026-02-26

### Added

- **em v2.0: Two-phase safety gate** — `em send` and `em reply` now require explicit `--confirm` flag, with preview before sending (`feat!: BREAKING`)
- **em v2.0: ICS calendar integration** — `em calendar <ID>` parses ICS attachments, extracts events, adds to Apple Calendar
- **em v2.0: IMAP watch** — `em watch start|stop|status|log` for real-time inbox monitoring via IMAP IDLE (experimental)
- **em v2.0: Folder CRUD** — `em create-folder <name>`, `em delete-folder <name>` for mailbox management
- **em v2.0: Enhanced attachments** — `em attach list <ID>`, get-by-filename support for targeted downloads
- **em v2.0: Help text** — `em calendar --help` with usage examples and flag documentation

### Fixed

- **Macro parser** — Now supports both `{=tex}` and `{=latex}` Quarto raw block formats (was only matching `{=tex}`)
- **Concept graph builder** — Handles simple YAML format `{introduces: [...], requires: [...]}` in addition to array-of-objects
- **8 integration test suites** — Fixed variable shadowing (`$path`, `$status`), stale worktree paths, format mismatches, cache path assertions
- **Dogfood violations** — Eliminated remaining raw `himalaya` calls in favor of `_em_himalaya_*` adapter layer

### Security

- **Safe config parser** — Replaced `source` of untrusted config files with key-value parser
- **jq injection prevention** — Replaced string interpolation with `--argjson` in all jq calls
- **Terminal-notifier sanitization** — Subject lines sanitized before passing to notification system
- **Message ID validation** — Validates format before using in himalaya commands
- **Folder name sanitization** — Null byte check and character validation on folder operations
- **AI extra args validation** — Validates additional arguments passed to AI backends

### Documentation

- em v2.0 tutorials, cookbook, and cross-links
- em v2.0 internal architecture documentation
- ZSH completions and API reference for new em subcommands
- Updated email dispatcher reference, guides, and help text

### Testing

- 47 test suites passing (0 failures, 2 expected timeouts)
- New: safety gate tests, folder CRUD tests, ICS/watch tests, dogfood quality tests
- New: version detection and security validation tests

---

## [7.4.2] - 2026-02-22

### Added

- **Atlas bridge (`at`)** — Enhanced bridge to Atlas CLI with styled help page, 10 warm-path commands (stats, plan, park, unpark, parked, dash, focus, triage, trail, session), and 4 ZSH-native fallbacks (catch, inbox, where, crumb) when Atlas is not installed
- **`_at_help()` function** — ADHD-friendly help page following dispatcher conventions (box header, MOST COMMON, QUICK EXAMPLES, categorized sections)
- **Atlas API contract** — Formal contract (`docs/ATLAS-CONTRACT.md`) specifying version compatibility, output formats, exit codes, and breaking change policy
- **Atlas contract tests** — 18 tests verifying bridge functions, help page, fallback behavior, and Atlas CLI compliance (`tests/test-atlas-contract.zsh`)
- **Atlas e2e tests** — 30 end-to-end tests covering help display, fallback commands, warm-path messages, capture roundtrip (`tests/e2e-atlas-bridge.zsh`)
- **Atlas dogfood tests** — 29 integration tests verifying bridge loading, help browser integration, doctor section, contract docs (`tests/dogfood-atlas-bridge.zsh`)
- **CI version guard**: new workflow blocks releases when FLOW_VERSION mismatches tag

### Fixed

- **Help browser** — Added all 15 dispatchers + at to regex and commands array (was only 8)
- **Help compliance** — Added `em` dispatcher to compliance checker (was missing from 15-dispatcher list)
- **Dispatcher counts** — Updated "12 dispatchers" → "15 dispatchers" across active docs, tests, and code comments
- **Homebrew formula**: selective install — reduce 74MB Cellar to ~4MB
- **Repo cleanup**: delete 62 stale root-level files (planning docs, scripts, artifacts)

### Documentation

- **`docs/commands/at.md`** — Full command reference page (synopsis, all subcommands, architecture diagram, integration table)
- **`docs/guides/ATLAS-INTEGRATION-GUIDE.md`** — Setup, bridge pattern, workflows (daily ADHD, capture-triage, project parking)
- **Updated 8 docs** — QUICK-REFERENCE, MASTER-DISPATCHER-GUIDE, MASTER-ARCHITECTURE, README, CLAUDE.md, CONTRIBUTING, doctor.zsh, mkdocs.yml

---

## [7.4.0] - 2026-02-20

### Added

- **`em` organize commands** — `em star`, `em thread`, `em snooze`, `em digest` for inbox management (#402)
- **`em` manage commands** — `em delete`, `em move`, `em restore`, `em flag`, `em todo`, `em event` with `--pick` multi-select (#403)
- **10 email tutorials** — step-by-step guides for all em subcommands (tutorials 27-36)
- **fzf multi-select** — `{+1}` pattern across all em pick modes with indicator keybinds (`Ctrl-F` star, `Ctrl-M` move, `Ctrl-O` todo, `Ctrl-E` event)

### Fixed

- **jq type mismatch** — `_em_star` now uses `tonumber` for ID comparison
- **printf format injection** — `_em_move` uses `%s` format specifiers
- **AppleScript injection** — sanitized inputs in `_em_create_reminder` and `_em_create_calendar_event`
- **Dead code removal** — removed 686 lines of duplicate function definitions

---

## [7.3.0] - 2026-02-18

### Added

- **`em ai` subcommand** — Runtime AI backend switching (`em ai claude|gemini|none|auto|toggle`), status display, and live `FLOW_EMAIL_AI` mutation
- **`em catch` command** — Email-to-task capture with AI summary, subject-line fallback, and `catch` integration
- **`extra_args` support** — Configurable CLI flags per backend (e.g., Gemini's `-e none` for fast startup via `FLOW_EMAIL_GEMINI_EXTRA_ARGS`)
- **fzf picker integration** — `Ctrl-T` keybind in `em pick` to capture emails as tasks inline
- 22 unit tests (`test-em-ai-switch.zsh`), 9 unit tests (`test-em-catch.zsh`), 38 E2E tests (`em-ai-e2e-tests.sh`)

---

## [7.2.1] - 2026-02-16

### Changed

- **Testing overhaul** — migrated 134 test files from inline frameworks to shared `test-framework.zsh`; 14 assertion helpers, mock registry (`create_mock`/`assert_mock_called`/`reset_mocks`), subshell isolation (`run_isolated`)
- **Removed semantic-release** — manual releases via `gh release create` + `/craft:release`; removed 5 devDependencies and `.releaserc.json`

### Added

- **Dogfood scanner** (`tests/dogfood-test-quality.zsh`) — meta-test that catches 4 anti-pattern categories: permissive exit codes, existence-only tests, unused output captures, inline frameworks
- **test_pass double-counting guard** — prevents inflated pass counts when `test_fail` already fired for a test case
- **`with_env` scalar limitation note** — documents that ZSH arrays/assoc arrays need manual save/restore

### Removed

- `semantic-release`, `@semantic-release/*`, `conventional-changelog-conventionalcommits` devDependencies
- `.releaserc.json` configuration file
- Semantic release CI workflow reference from QUALITY-GATES.md

---

## [7.2.0] - 2026-02-16

### Changed

- **`work` command no longer auto-opens editor** — `work flow` now just cd's to project and shows context without launching an editor
- **New `-e`/`--editor` flag** — explicitly request an editor: `work flow -e` (uses `$EDITOR`), `work flow -e code` (VS Code), etc.
- **Claude Code editor modes** — `work flow -e cc` (acceptEdits), `-e ccy` (yolo), `-e cc:new` (new Ghostty window)
- **Positional editor arg deprecated** — `work proj nvim` still works but shows deprecation warning; use `work proj -e nvim` instead
- **New `_work_launch_claude_code()` function** — handles current terminal, new window, and yolo Claude Code modes

### Added

- 39 new tests in `tests/test-work.zsh` (70 total) — covers `-e` flag parsing, Claude Code modes, deprecation warning, help output, edge cases, `.STATUS` parsing, finish/hop help, teaching workflow, first-run welcome, token validation

### Documentation

- Updated `docs/commands/work.md` — new synopsis, `-e` flag, Claude Code editors, deprecation notice
- Updated `docs/help/QUICK-REFERENCE.md` — work command examples with `-e` flag

---

## [7.1.0] - 2026-02-14

### Changed

- **`dot` dispatcher split into 3 focused dispatchers** — `dots` (dotfiles/chezmoi), `sec` (secrets/Keychain/Bitwarden), `tok` (tokens/create/rotate/expire)
- **Internal function renames** — `_dot_*` shared helpers renamed to `_dotf_*`; dispatcher-specific functions use `_dots_*`, `_sec_*`, `_tok_*` prefixes
- **`flow doctor --dot` flag preserved** for backward compatibility
- **15 dispatchers total** (was 13) — `dot` replaced by `dots`, `sec`, `tok`
- Dispatcher count in docs, architecture diagrams, and CLAUDE.md updated to 15
- Test suite: 45/45 passing (186 test files)

### Added

- `docs/guides/MIGRATION-DOT-SPLIT.md` — complete migration guide with before/after command tables
- `docs/tutorials/12-dot-dispatcher.md` — rewritten for dots/sec/tok split

### Documentation

- Updated MASTER-ARCHITECTURE.md, MASTER-DISPATCHER-GUIDE.md, QUICK-REFERENCE.md, index.md for 15-dispatcher architecture

---

## [7.0.2] - 2026-02-12

### Added

- **Email doctor integration** — `flow doctor` now includes an EMAIL section when the `em` dispatcher is loaded
  - `_doctor_check_email()` — checks himalaya (required, version >= 1.0.0), w3m/lynx/pandoc (any-of), glow, email-oauth2-proxy, terminal-notifier, AI backend (claude/gemini)
  - `_doctor_check_email_cmd()` — per-dep checker with level tracking (required/recommended/optional/conditional)
  - `_doctor_email_connectivity()` — IMAP ping, OAuth2 proxy status, SMTP config validation (verbose mode, 5s timeout per test)
  - `_doctor_email_setup()` — guided himalaya config wizard with provider auto-detection (Gmail, Outlook, Yahoo, iCloud)
  - `_doctor_fix_email()` — install missing email brew/pip packages in fix mode
  - Conditional gate: EMAIL section only appears when `em()` function is loaded
  - Config summary: AI backend, timeout, page size, folder, config file path
  - Deduplication: shared deps (fzf, bat, jq) checked in earlier sections, skipped in email
- **Email category in fix mode menu** — `flow doctor --fix` includes "Email Tools" category with brew + pip install support
- **56 new test assertions** across 3 email doctor test suites:
  - `test-doctor-email.zsh` (13 tests) — function existence, conditional gates, tracking arrays, config summary, semver comparison
  - `test-doctor-email-e2e.zsh` (20 tests) — full E2E with PATH manipulation, fake binaries, isolated XDG config
  - `test-doctor-email-interactive.zsh` (23 tests) — headless interactive testing: confirm branching, menu selection, install simulation, guided setup wizard, cancel/edge cases

### Fixed

- **`_doctor_select_fix_category` crash** — `${[[ ... ]]}` inline plural pattern inside associative array assignments caused "bad output format specification" → replaced with pre-computed suffix variables for all 4 category_info lines (tokens, tools, aliases, email)

### Documentation

- Updated `docs/commands/doctor.md` — EMAIL dependency table, verbose connectivity section, fix mode email example, guided setup wizard, updated key functions list
- Updated `docs/reference/REFCARD-DOCTOR.md` — EMAIL category (#6→#11), email in fix mode menu, `--yes`/`-y` option, email integration entry

---

## [7.0.1] - 2026-02-12

### Added

- **Himalaya Neovim integration docs** — dedicated setup guide, tutorial, and quick reference for in-editor email with AI actions
- 3 himalaya test suites with file-existence guards for portability
- Cross-reference links between CLI and Neovim email documentation

### Fixed

- **MASTER-ARCHITECTURE.md** — added em dispatcher to diagram (was showing 12, now 13), added himalaya CLI to Layer 0 integrations
- **HIMALAYA-SETUP.md** — restored original CLI setup content that was overwritten by Neovim guide; Neovim content split to `HIMALAYA-NVIM-SETUP.md`

---

## [7.0.0] - 2026-02-12

### Added

- **Email dispatcher (`em`)** — 13th smart dispatcher for ADHD-friendly email management via himalaya CLI; 18 subcommands, 6-layer architecture, AI classify/summarize/draft, fzf picker, smart rendering, batch triage with `em respond`
- **Himalaya Neovim integration docs** — dedicated setup guide (`HIMALAYA-NVIM-SETUP.md`), tutorial (`33-himalaya-email.md`), and quick reference (`REFCARD-HIMALAYA.md`) for in-editor email with AI actions (summarize, draft reply, extract todos, compose)
- **Email nav section** — new `Email` top-level nav in mkdocs with CLI and Editor (Neovim) subsections
- 3 himalaya test suites — automated, headless keybind, and interactive tests with file-existence guards for portability

### Changed

- `HIMALAYA-SETUP.md` restored to CLI-only content (OAuth2, IMAP/SMTP, Keychain); Neovim content split to `HIMALAYA-NVIM-SETUP.md`
- Test suite: 45/45 passing (181 test files, up from 148)

---

## [6.7.1] - 2026-02-10

### Fixed

- **False positive production conflicts (#372)** — `_git_detect_production_conflicts()` now uses `--is-ancestor` fast path and `git log --no-merges` to ignore `--no-ff` merge commits from previous deploys; accumulated merge commits (60+ in STAT-545) no longer permanently block `teach deploy`
- **Three-dot diff syntax** — deploy preflight math check now uses `...` (symmetric difference) instead of `..` for correct "what's new on draft" semantics

### Added

- **Auto back-merge** — after `teach deploy --direct`, draft branch is automatically synced with production via fast-forward merge (step 6/6); prevents #372 recurrence
- **`teach deploy --sync`** — manual branch sync command: merges production into draft (ff-only first, falls back to regular merge)
- **`_deploy_commit_failure_guidance()` helper** — DRY extraction of 3-option commit failure message (replaces 3 duplicate blocks)
- **ZSH `always` block cleanup** — deploy body wrapped in `{ } always { _deploy_cleanup_globals }` for guaranteed global cleanup on all exit paths
- **7 dedicated conflict detection tests** — unit tests for `_git_detect_production_conflicts` covering merge commits, ancestry, back-merge, and accumulation scenarios
- **16 new E2E + dogfood test assertions** for back-merge sync, `--sync` flag, skip status, and three-dot diff verification

### Changed

- Direct merge deploy: 5 steps → 6 steps (new sync step)
- `_deploy_step()` now supports `skip` status for reporting skipped steps
- Test suite: 43/43 passing (144 test files, up from 143)

---

## [6.7.0] - 2026-02-10

### Added

- **Display math validation** — pure ZSH state machine (`_check_math_blanks`) detects blank lines and unclosed `$$` blocks in `.qmd` files (PR #368)
- **Pre-commit gate** — lint-staged validates `.qmd` files at commit time via `scripts/check-math.zsh`
- **Deploy preflight: math check** — display math validation runs as check 3 of 5 during `teach deploy`; CI mode blocks, interactive warns
- **Quality Gates documentation** — new `docs/guides/QUALITY-GATES.md` mapping every validation layer from keystroke to production
- **41 new test assertions** across 3 suites (unit, E2E with sandboxed repos, dogfood against demo course)

### Changed

- Deploy preflight checks renumbered: unpushed commits → check 4, production conflicts → check 5
- Test suite: 42/42 passing (143 test files, up from 140)

---

## [6.6.0] - 2026-02-09

### Added

- **Deploy safety: trap handler** — direct merge and PR modes now auto-return to draft branch on any error or signal (EXIT, INT, TERM)
- **Deploy safety: uncommitted changes prompt** — `teach deploy` with dirty tree offers smart commit-and-continue instead of blocking; CI mode fails fast with clear error
- **Deploy safety: pre-commit hook recovery** — 3-option actionable message on commit failure (fix & retry, skip validation with `QUARTO_PRE_COMMIT_RENDER=0`, force with `--no-verify`)
- **Deploy summary: GitHub Actions link** — deployment summary box now includes a direct link to GitHub Actions (supports SSH and HTTPS remotes)
- **7 new test assertions** for deploy safety features (trap handler, Actions URL variants, hook failure, dirty tree detection)

### Changed

- Pre-flight check no longer hard-fails on dirty working tree; delegates to new uncommitted changes handler
- Test suite: 42/42 passing (58 deploy-v2 unit tests, up from 50)

---

## [6.5.0] - 2026-02-08

### Added

- **Teach Doctor v2** — two-mode health check architecture (PR #360)
  - Quick mode (default, < 3s): CLI deps, R + renv, config, git (4 categories)
  - Full mode (`--full`): all 11 categories including per-package R checks, quarto ext, scholar, hooks, cache, macros, style
  - Health indicator (green/yellow/red dot) on `teach` startup
  - `--fix`, `--ci`, `--json`, `--verbose`, `--brief` flags
  - Batch R package check, renv-aware detection
- **Macro registry rename** — `cache.yml` → `registry.yml` (backwards compatible)
- **162 new test assertions** across 3 new suites (unit, e2e, dogfood)
- **New tutorial** — Doctor v2 walkthrough (`tutorials/32-teach-doctor.md`)
- **New refcard** — Doctor quick reference (`reference/REFCARD-DOCTOR.md`)

### Fixed

- Spinner cleanup trap on unexpected exit (INT/TERM)
- Health indicator auto-refresh removed (was adding latency)
- Doc count consistency: "10 categories" → "11 categories"

### Changed

- Test suite: 40/40 → 42/42 passing

---

## [6.4.3] - 2026-02-06

### Fixed

- **ZSH `local path=` bug** — `local path=` inside functions shadows ZSH's `$path` array (tied to `$PATH`), silently breaking all external command calls (yq, sed, jq, etc.). Renamed 20+ instances across lib/ and commands/ to safe names (`src_path`, `project_path`, `plugin_path`, etc.)
- **`teach style show` error** — "yq required" false error caused by the `local path=` shadowing bug
- **Missing teaching style config** — added `teaching_style` section to `.flow/teach-config.yml`

### Added

- **Regression test** — scans all production code for `local path=`, `for path in`, `local fpath=`, `local cdpath=` patterns (10 assertions)
- **Full-plugin dogfood test** — sources `flow.plugin.zsh` and verifies all 12 dispatchers, core commands, help output, library functions, plugin system, and runtime safety (56 assertions)
- **Core commands e2e test** — status CRUD, catch, win/yay, doctor, project type detection for Node/R/Python/Quarto (22 assertions)
- **Plugin system e2e test** — full lifecycle: create, install, list, dev-mode symlink, remove (18 assertions)
- **run-all.sh expanded** — 26 to 34 passing tests (8 new + 4 existing wired in)
- **Non-interactive test conversion** — converted 6 timeout tests (test-dash, test-work, test-doctor, test-adhd, test-flow, e2e-teach-analyze) to non-interactive sourcing pattern. Test suite now at 40/40 passing with 0 timeouts

---

## [6.4.2] - 2026-02-04

### Removed

- **54 orphaned doc pages** — planning archives, obsolete guides, duplicate tutorials, stale implementation notes (32,636 lines removed)

### Added

- **`docs/internal/` directory** — conventions and contributor templates organized into internal/
- **3 nav entries** — Doctor Token Guide, Prompt Dispatcher Guide, Date Automation tutorial

### Fixed

- 10 broken cross-references across testing, teaching, and help docs
- `mkdocs.yml` exclude globs updated for internal/ subdirectories

### Documentation

- CLAUDE.md updated with accurate file counts (62 lib, 31 commands, 126 test files)
- CHANGELOG.md rewritten to Keep a Changelog format (2442 → 576 lines)
- Zero MkDocs build warnings

---

## [6.4.1] - 2026-02-04

### Added

- **Deploy Step Progress** - 5-step progress indicator for direct merge mode
  - Replaces inline `[ok]` markers with numbered `[1/5]..[5/5]` steps
  - States: ✓ done, ⏳ active, ✗ fail
  - `_deploy_step()` helper function

- **Deployment Summary Box** - Post-deploy summary for both modes
  - Shows mode, files changed (+/-), duration, commit hash, site URL
  - Direct mode: site URL from config
  - PR mode: PR URL from GitHub API
  - `_deploy_summary_box()` helper function

### Fixed

- Git checkout stdout noise suppressed during deploy steps (`>/dev/null 2>&1`)

### Documentation

- Updated `REFCARD-DEPLOY-V2.md` output format section
- Updated `31-teach-deploy-v2.md` tutorial expected output
- Updated `TEACH-DEPLOY-GUIDE.md` with step progress and summary box

### Tests

- 20 new tests: 14 unit (step progress + summary box) + 6 E2E assertions

---

## [6.4.0] - 2026-02-03

### Added

- **Teach Deploy v2** (`teach deploy --direct`) - Direct merge deployment with 8-15s cycle time
  - `--direct` / `-d` - Direct merge deploy (draft → main, push)
  - `--dry-run` / `--dry` - Preview deploy without side effects
  - `--rollback [N]` / `--rb [N]` - Forward rollback via `git revert` (N=display index)
  - `--history` / `--hist` - View deploy history table
  - `--ci` - Non-interactive CI mode (auto-detected when no TTY)
  - `-m "message"` - Custom commit message
  - Smart commit messages - auto-categorize by file type (content, config, infra, deploy)
  - `.STATUS` auto-update - Sets `last_deploy`, `deploy_count`, `teaching_week`

- **Deploy History Tracking** (`.flow/deploy-history.yml`) - Append-only YAML history
  - Records timestamp, mode, commit hashes, branch, file count, user, duration
  - `yq`-based reading for list/get/count operations
  - YAML injection prevention via single-quote escaping

- **Deploy Rollback** - Forward rollback via `git revert`
  - Interactive picker or explicit index (`--rollback 1`)
  - Merge commit detection with `-m 1` parent specification
  - Rollback recorded in history with `mode: "rollback"`
  - CI mode requires explicit index (no interactive picker)

### Fixed

- Merge commit rollback now detects parent count and uses `git revert -m 1`
- `commit_before` captures target branch HEAD (not current branch)
- Dirty worktree guard prevents deploy with uncommitted changes
- Stderr capture pattern prevents silent failures (replaced `2>/dev/null` with `$(cmd 2>&1)`)
- Dead dry-run code path fixed (was unreachable due to wrong condition)
- `_deploy_cleanup_globals` prevents variable leakage between calls

### Documentation

- `docs/guides/TEACH-DEPLOY-GUIDE.md` (1,092 lines) - Complete user guide
- `docs/reference/REFCARD-DEPLOY-V2.md` (216 lines) - Quick reference card
- `docs/tutorials/31-teach-deploy-v2.md` (336 lines) - Step-by-step tutorial
- `docs/reference/MASTER-API-REFERENCE.md` - 14 new function entries

### Tests

- 81 new tests: 36 unit + 22 integration + 23 E2E
- 51-test dogfooding suite against demo-course fixture
- Merge commit rollback regression tests (diverged branches, parent detection)

---

## [5.20.0] - 2026-01-28

### Added

- **Template Management System** (`teach templates`) - Create content from reusable templates (#301, #302)
  - `teach templates list` - View available templates by type (content/prompts/metadata/checklists)
  - `teach templates new <type> <week>` - Create from template with variable substitution
  - `teach templates validate` - Check template syntax and variables
  - `teach templates sync` - Update project templates from plugin defaults
  - Variable substitution: `{{WEEK}}`, `{{TOPIC}}`, `{{COURSE}}`, `{{DATE}}`, `{{INSTRUCTOR}}`
  - Template types: content (.qmd starters), prompts (AI generation), metadata, checklists
  - Resolution order: Project templates override plugin defaults

- **Lesson Plan Migration** (`teach migrate-config`) - Extract embedded lesson plans (#298, #300)
  - Separates course metadata from curriculum content
  - Creates `.flow/lesson-plans.yml` from embedded `semester_info.weeks`
  - `--dry-run` - Preview migration without changes
  - `--force` - Skip confirmation prompt
  - `--no-backup` - Don't create `.bak` backup file
  - Automatic backup creation for safety
  - Backward compatible (old format works with deprecation warning)

### Fixed

- **Token Age Bug** - Correct Keychain metadata field for expiration calculation (#302)
  - Fixed `cdat` → `mdat` field usage for token creation date
  - Accurate expiration warnings for GitHub tokens

### Documentation

- **API Documentation Phase 1** (#303)
  - 9 core libraries documented with 86 functions
  - MASTER-API-REFERENCE.md created (26.1% coverage)
  - Documentation dashboard with coverage metrics

- **New Tutorials**
  - Tutorial 24: Template Management (430 lines)
  - Tutorial 25: Lesson Plan Migration (328 lines)

- **Reference Cards**
  - REFCARD-TEMPLATES.md - Template quick reference

- **Fixes**
  - 14 broken anchor links fixed across 10 files
  - 442 markdown lint violations resolved
  - Added Aliases section to MASTER-DISPATCHER-GUIDE.md

### Tests

- Template management test suite (560 lines)
- Lesson plan extraction test suite (954 lines)

---

## [5.15.1] - 2026-01-21

### Documentation

- **ARCHITECTURE-OVERVIEW.md** - System architecture with Mermaid diagrams (~365 lines)
- **V-DISPATCHER-REFERENCE.md** - V/Vibe dispatcher documentation (~275 lines)
- **DOCUMENTATION-COVERAGE.md** - Documentation coverage report with metrics
- Updated mkdocs.yml navigation for new reference docs
- Added teach prompt command specs (paused for Scholar coordination)

---

## [5.15.0] - 2026-01-21

### Added

- **Comprehensive Help System** - Complete help system for all teach commands (#281)
  - 18 help functions covering all teach sub-commands
  - Progressive disclosure UX pattern
  - ADHD-friendly design principles
  - Contextual examples in every help message

- **Teaching Prompts Templates** - Claude Code prompts for statistics courses (#283)
  - `lecture-notes.md` - 20-40 page instructor lecture notes
  - `revealjs-slides.md` - RevealJS presentation generation
  - `derivations-appendix.md` - Mathematical derivation appendices
  - `README.md` - Template usage guide

- **Lecture-to-Slides Conversion** - Convert lecture notes to slides (#284)
  - `teach slides --from-lecture FILE` - Convert specific lecture file
  - `teach slides --week N` - Auto-detect lecture from config
  - `teach slides --dry-run` - Preview content analysis
  - LaTeX preservation (math expressions intact)
  - Multi-part week support

### Documentation

- **HELP-SYSTEM-GUIDE.md** - 800-line comprehensive guide
- **REFCARD-HELP-SYSTEM.md** - 450-line quick reference card
- **V-DISPATCHER-REFERENCE.md** - V/Vibe dispatcher documentation
- **ARCHITECTURE-OVERVIEW.md** - System architecture with Mermaid diagrams
- **DOCUMENTATION-COVERAGE.md** - Documentation coverage report

### Tests

- 77 tests passing (100%)

---

## [5.14.0] - 2026-01-19

### Added

- **Teaching Workflow v3.0 Phase 1** - Complete teaching workflow overhaul (#272)

  **Wave 1 - Foundation:**
  - `teach doctor` - Comprehensive environment health check
    - Dependency validation (yq, git, quarto, gh, examark, claude)
    - Config validation with schema checking
    - Git status verification (branch, remote, clean state)
    - Scholar integration checks
    - Flags: `--quiet`, `--json`, `--fix` (interactive install)
  - Help system enhancement - All 10 sub-commands now have `--help` with EXAMPLES
  - Removed standalone `teach-init` command (integrated into dispatcher)

  **Wave 2 - Backup System:**
  - Automated backup system with timestamped snapshots (`.backups/<name>.<YYYY-MM-DD-HHMM>/`)
  - Content-type retention policies (archive vs semester)
    - Assessments (exam/quiz/assignment): archive (keep forever)
    - Syllabi/rubrics: archive (keep forever)
    - Lectures/slides: semester (clean after semester end)
  - Interactive delete confirmation with file preview
  - Archive management for semester-end cleanup
  - 343 lines of backup helper functions

  **Wave 3 - Enhancements:**
  - Enhanced `teach status` - Added deployment status and backup summary sections
  - Deploy preview - Shows changes preview before PR creation (file list, diff viewer)
  - Scholar template selection - `--template` flag for output customization
  - Lesson plan auto-loading - Automatic `--context lesson-plan.yml` when present
  - `teach init` reimplementation:
    - `--config FILE` to load external configuration
    - `--github` to create GitHub repository automatically
    - Non-interactive mode for automation
    - Default config generation improvements

### Changed

- **BREAKING:** `teach-init` command removed (use `teach init` instead)
- `teach doctor` is now the primary environment validation command
- All teach sub-commands support `--help` flag with detailed examples
- Deploy workflow now includes preview step (can skip with `--direct-push`)

### Documentation

- **TEACHING-WORKFLOW-V3-GUIDE.md** - 25,000+ lines complete workflow guide
- **BACKUP-SYSTEM-GUIDE.md** - 18,000+ lines deep dive with API reference
- **TEACH-DISPATCHER-REFERENCE-v3.0.md** - 10,000+ lines command reference
- **REFCARD-TEACHING-V3.md** - Quick reference card for v3.0 features
- **TEACHING-V3-MIGRATION-GUIDE.md** - Complete v2.x → v3.0 upgrade guide
- **TEACHING-V3-WORKFLOWS.md** - 7 comprehensive Mermaid diagrams

### Tests

- 73 comprehensive tests (100% passing)
  - 45 automated tests (syntax, features, integration)
  - 28 interactive tests (human-guided QA)
- Test coverage: 100% of v3.0 features

### Migration

Users upgrading from v2.x should:
1. Replace `teach-init` with `teach init` in all scripts
2. Run `teach doctor` to validate environment
3. Review backup retention policies in config
4. See TEACHING-V3-MIGRATION-GUIDE.md for complete guide

---

## [5.13.0] - 2026-01-18

### Added

- **WT Workflow Enhancement** - Enhanced worktree management (#267)

  **Phase 1 - Enhanced wt Default:**
  - `wt` now shows formatted table with status icons and session indicators
  - `wt <project>` filters worktrees by project name
  - Status icons: ✅ active, 🧹 merged, ⚠️ stale, 🏠 main
  - Session detection: 🟢 active (<30m), 🟡 recent (<24h), ⚪ none

  **Phase 2 - pick wt Actions:**
  - Multi-select worktrees with Tab key for batch operations
  - Ctrl-X to delete selected worktree(s) with confirmation
  - Ctrl-R to refresh cache and show updated overview
  - Safe branch deletion: tries `-d` first, prompts for `-D` if needed

- **Teach/Scholar Enhancement** - 9 Scholar wrapper commands (#268)

  **Content Generation:**
  - `teach generate quiz` - Generate quizzes with `--style` and content flags
  - `teach generate exam` - Create comprehensive exams
  - `teach generate homework` - Create homework assignments
  - `teach generate lecture` - Generate lecture notes
  - `teach generate rubric` - Create grading rubrics
  - `teach generate syllabus` - Generate course syllabi
  - `teach generate slides` - Create presentation slides
  - `teach generate feedback` - Generate student feedback
  - `teach generate solution` - Create solution keys

  **Smart Defaults:**
  - Auto-detect current week from teach-config.yml
  - `--content-preset` for style bundles (minimal, standard, comprehensive, exam)
  - Content modifiers: `+math`, `-examples`, `+code`, `+diagrams`
  - Output formats: `--format md|pdf|docx|typst`

  **Interactive Features:**
  - `--interactive` wizard mode for step-by-step generation
  - `--revise` workflow for iterating on content
  - `--context` integration with course materials
  - YAML-driven lesson plans with `--lesson`

### Documentation

- **Scholar Enhancement Tutorial Series** - 3-part comprehensive guide
  - Getting Started (14 sections, installation → first generation)
  - Intermediate Guide (batch generation, revision workflow, YAML integration)
  - Advanced Guide (custom presets, MCP integration, automation)
- **8 GIF Demos** - Visual tutorials for all major workflows
- **API Reference** - 1,100+ lines of technical specifications
- **Architecture Diagrams** - Component interaction, data flow, state management

### Tests

- 45 teach/scholar tests (100% passing)
- 23 wt-enhancement tests (22 passing, 1 env issue)
- Performance fix: cached `git branch --merged` before loop

---

## [5.12.0] - 2026-01-17

### Added

- **Teaching Dates Automation** - Centralized date management (#260)
  - `teach dates sync` - Update all course dates from single config
  - `teach dates init` - Semester rollover wizard
  - `teach dates status` - Check date consistency
  - `teach dates validate` - Validate date configuration
  - Selective sync: `--assignments`, `--lectures`, `--syllabus`, `--file`
  - Dry-run mode for safe preview

- **Date Parser Module** - 620 lines, 8 functions
  - `_date_normalize()` - Convert any format to YYYY-MM-DD
  - `_date_add_days()` - Date arithmetic
  - `_date_parse_quarto_yaml()` - Extract YAML frontmatter
  - `_date_compute_from_week()` - Week + offset calculation
  - Cross-platform support (GNU/BSD date)

- **pick wt Support** - Worktree selection in project picker
  - Session indicators (🟢🟡⚪) in worktree list
  - Filter by project name
  - Frecency sorting for recent projects

### Documentation

- Teaching Dates Guide (1,885 lines)
- Date Parser API Reference (1,256 lines)
- Config Schema Reference (603 lines)
- Architecture documentation (960 lines)
- Updated Tutorial 14 with dates section

### Tests

- 94 tests total (100% passing)
  - 45 date-parser unit tests
  - 33 dispatcher unit tests
  - 16 integration tests

---

## [5.11.0] - 2026-01-16

### Added

- **Teaching + Git Integration** - Complete 5-phase git workflow for teaching projects (#257)

  **Phase 1 - Smart Post-Generation Workflow:**
  - Interactive commit prompts after content generation
  - Auto-generated commit messages with Scholar co-authorship
  - Three workflow options: Review in editor | Commit now | Skip
  - Optional push to remote

  **Phase 2 - Branch-Aware Deployment:**
  - `teach deploy` creates PRs from draft → main
  - Pre-flight checks (clean state, no conflicts, no unpushed commits)
  - Auto-generated PR bodies with commit lists and deploy checklists
  - Interactive rebase support for production conflicts

  **Phase 3 - Git-Aware teach status:**
  - `teach status` displays uncommitted teaching files
  - Interactive cleanup workflow (commit/stash/diff/skip)
  - Smart filtering of teaching content paths only

  **Phase 4 - Teaching Mode Configuration:**
  - New `workflow` section in teach-config.yml
  - `teaching_mode: true` - Streamlined auto-commit workflow
  - `auto_commit: true` - Auto-commit after content generation
  - `auto_push: false` - Safety: manual push control
  - Backward compatible (defaults to false)

  **Phase 5 - Git Initialization for Fresh Repos:**
  - `teach init --no-git` - Skip git initialization
  - Auto-initializes git repository for fresh projects
  - Creates teaching-specific .gitignore template
  - Sets up draft and main branches
  - Makes initial commit with conventional commits format
  - Offers GitHub repo creation via gh CLI

- **New git-helpers.zsh library** - 15+ git integration functions
  - `_git_teaching_commit_message()` - Generate conventional commits
  - `_git_teaching_files()` - Detect uncommitted teaching content
  - `_git_create_deploy_pr()` - Create deployment PRs
  - `_git_detect_production_conflicts()` - Conflict detection
  - `_git_generate_pr_body()` - Auto-generate PR descriptions

- **New .gitignore template** - Teaching-specific patterns
  - Quarto output directories (`/.quarto/`, `/_site/`)
  - Solution directories (`**/solutions/`, `**/answer-keys/`)
  - Student work (`submissions/`, `grades/`)
  - R/Python environments (renv, venv, **pycache**)
  - macOS artifacts (.DS_Store)

- **Configuration schema updates** - teach-config.yml
  - New `git` section (draft_branch, production_branch, auto_pr, require_clean)
  - New `workflow` section (teaching_mode, auto_commit, auto_push)
  - Full JSON schema validation support

### Fixed

- **teach-init --no-git template installation** - Now installs templates even when git is skipped
- **Teaching file detection** - `_git_teaching_files()` now detects individual untracked files (not just directories)

### Tests

- 16 integration tests (100% passing)
- `tests/simple-integration-test.zsh` - Fast verification suite
- `tests/integration-test-suite.zsh` - Comprehensive test suite
- Tests cover all 5 phases of git integration

### Documentation

- Updated `docs/reference/MASTER-DISPATCHER-GUIDE.md` - Complete teach dispatcher git features
- Added Phase 1-5 examples and workflows
- Added git configuration reference
- Updated CLAUDE.md with all phase completion statuses

---

## [5.4.1] - 2026-01-12

### Added

- **`teach` dispatcher** - Unified teaching workflow commands (#230)
  - `teach init` - Initialize teaching workflow (wraps teach-init)
  - `teach exam` - Create exam/quiz (wraps teach-exam)
  - `teach deploy` - Deploy draft → production
  - `teach archive` - Archive semester
  - `teach config` - Edit teach-config.yml
  - `teach status` - Show project status
  - `teach week` - Show current week number
  - Shortcuts: `i`, `e`, `d`, `a`, `c`, `s`, `w`

- **Non-interactive mode for teach-init** (`-y`/`--yes` flag)
  - Accept safe defaults without prompts
  - Strategy 1: In-place conversion (preserves history)
  - Auto-exclude renv/ from git
  - Skip GitHub push (push manually later)
  - Use auto-suggested semester dates

- **ADHD-friendly completion summary**
  - Visual box showing "What Just Happened"
  - Rollback instructions with exact commands
  - "Next Steps" section with work/deploy workflow

- **Help flags for workflow commands**
  - `work -h`, `work --help`, `work help`
  - `hop -h`, `hop --help`, `hop help`
  - `teach-init -h`, `teach-init --help`, `teach-init help`

### Fixed

- **Already-initialized detection** - `teach-init` now detects already-initialized projects and prevents re-migration errors (#228)

### Documentation

- New `docs/commands/teach.md` command reference
- Updated DISPATCHER-REFERENCE.md with teach dispatcher (#10)
- Updated REFCARD-TEACHING.md to v2.1
- 19 new tests for teach-init UX enhancements

---

## [4.9.1] - 2026-01-06

### Fixed

**Two critical UX bugs discovered during Phase 2 dogfooding:**

1. **Help Browser Preview Pane** - Fixed "command not found" errors
   - **Problem:** `flow help -i` preview pane showed "command not found: dash" instead of help text
   - **Root Cause:** fzf `--preview` runs in isolated subshell without plugin loaded
   - **Solution:** Created `_flow_show_help_preview()` helper function following existing pattern from `lib/tui.zsh`
   - **Files Changed:** `lib/help-browser.zsh` (+18 lines, -13 lines simplified)
   - **Tests Added:** `tests/test-help-browser-preview.zsh` (6 tests, all passing)
   - **Pattern:** Helper functions run in current shell, avoiding subshell isolation

2. **Missing `ccy` Alias** - Added to alias reference command
   - **Problem:** `flow alias cc` didn't show `ccy` (shortcut for `cc yolo`)
   - **Root Cause:** Alias defined in `cc-dispatcher.zsh` but not added to `alias.zsh`
   - **Solution:** Added `ccy` to both summary and detailed views, updated counts
   - **Files Changed:** `commands/alias.zsh` (updated counts 2→3, 28→29)
   - **Tests Added:** Updated Test 22 in `test-phase2-features.zsh`
   - **Prevention:** Added checklist for new alias additions

**Test Results:**
- All 47 tests passing
- 6 new preview tests + 1 updated alias test
- Full regression coverage maintained

**Documentation:**
- `BUG-FIX-help-browser-preview.md` (168 lines)
- `BUG-FIX-ccy-alias-missing.md` (171 lines)

---

## [4.8.1] - 2026-01-05

### Changed

- **Documentation overhaul** - Homebrew now the primary installation method (#165)
  - README.md: Homebrew moved to top with ⭐ designation
  - docs/index.md: Homebrew tab added first with "No shell config needed!" note
  - docs/getting-started/installation.md: Complete rewrite
    - Homebrew as first method with benefits list
    - "No reload needed" note for Homebrew users
    - Added Homebrew sections to Updating and Uninstalling
    - Added Homebrew-specific troubleshooting
  - docs/getting-started/faq.md: Added "How do I install flow-cli?" with Homebrew first
  - Better onboarding: One command (`brew install`) vs plugin manager configuration
  - Faster time-to-first-command: ~30 seconds vs ~5-10 minutes

---

## [4.5.5] - 2025-12-31

### Fixed

- **FLOW_VERSION sync** - `flow --version` now shows correct version (was stuck at 3.6.0)
- **Release script** - Now updates `flow.plugin.zsh` version automatically
- **Docs CI** - Added missing `mkdocs-exclude` plugin to workflow

### Changed

- **Homebrew formula** updated to v4.5.5
- **awesome-zsh-plugins PR** - [#2058](https://github.com/unixorn/awesome-zsh-plugins/pull/2058) submitted (all checks pass)

---

## [4.5.4] - 2025-12-31

### Added

- **Repo is now public** - curl install works for everyone
- **Homebrew formula** - `brew install Data-Wise/tap/flow-cli`
- **Uninstall script** - `curl .../uninstall.sh | bash`
- **awesome-zsh-plugins entry** - Ready to submit PR

---

## [4.5.3] - 2025-12-31

### Added

- **Version pinning for all install methods**
  - Antidote: `FLOW_VERSION=v4.5.0` → adds `Data-Wise/flow-cli@v4.5.0`
  - Zinit: `FLOW_VERSION=v4.5.0` → uses `zinit ice ver"v4.5.0"`
  - Oh-my-zsh/Manual: Git checkout after clone
- **28 unit tests** - Added 2 plugin manager version tests

---

## [4.5.2] - 2025-12-31

### Added

- **Version pinning** - Install specific versions with `FLOW_VERSION`
  - `FLOW_VERSION=v4.5.1 curl -fsSL .../install.sh | bash`
  - Works with oh-my-zsh and manual install methods
  - Graceful error if version tag not found
- **Alpine Linux support** - Docker tests now include Alpine 3.19/3.20
  - Smaller containers for faster CI
  - Package manager detection (apk vs apt-get)
- **26 unit tests** - Added 4 FLOW_VERSION tests

---

## [4.5.1] - 2025-12-31

### Added

- **Install script tests** - 22 unit tests for `install.sh`
  - Detection tests for all 4 plugin managers
  - Idempotency tests
  - Script validation tests
- **Docker integration tests** - End-to-end install testing
  - Ubuntu 22.04, 24.04
  - Debian Bookworm, Bullseye
  - Full plugin sourcing and command verification
- **CI improvements**
  - Install tests run on Ubuntu and macOS
  - Release workflow requires install tests to pass

---

## [4.5.0] - 2025-12-31

### Added

- **One-liner installer** - `curl -fsSL .../install.sh | bash`
  - Auto-detects plugin manager (antidote → zinit → oh-my-zsh → manual)
  - Idempotent installation (safe to run multiple times)
  - Color-coded output with quick start guide
- **Installation methods table** in README for easy comparison
- **Improved installation docs** with time estimates, checkpoints, and tabs

### Changed

- Rewrote `docs/getting-started/installation.md` with MkDocs Material tabs
- Added troubleshooting and uninstalling sections

---

## [4.4.3] - 2025-12-30

### Added

- **CI automation** - All 8 dispatcher tests now run in GitHub Actions
  - Ubuntu: 8 individual test steps for granular feedback
  - macOS: 7 combined + 1 separate (tm) step
  - TM tests use `continue-on-error` (requires aiterm)

### Changed

- Split tm dispatcher tests on macOS for graceful handling

---

## [4.4.2] - 2025-12-30

### Added

- **Complete dispatcher test coverage** - 85 new tests across 5 files
  - `test-r-dispatcher.zsh` (16 tests) - R package dev commands
  - `test-qu-dispatcher.zsh` (17 tests) - Quarto publishing
  - `test-mcp-dispatcher.zsh` (21 tests) - MCP server management
  - `test-tm-dispatcher.zsh` (19 tests) - Terminal manager
  - `test-obs-dispatcher.zsh` (12 tests) - Obsidian integration

### Changed

- All 8 dispatchers now have test coverage (cc, g, wt, mcp, r, qu, tm, obs)

---

## [4.4.1] - 2025-12-30

### Added

- **9 dispatcher reference pages** - Complete documentation for all dispatchers
  - CC-DISPATCHER-REFERENCE.md - Claude Code launcher
  - G-DISPATCHER-REFERENCE.md - Git workflows (452 lines)
  - MCP-DISPATCHER-REFERENCE.md - MCP server management
  - OBS-DISPATCHER-REFERENCE.md - Obsidian integration
  - QU-DISPATCHER-REFERENCE.md - Quarto publishing
  - R-DISPATCHER-REFERENCE.md - R package development
  - TM-DISPATCHER-REFERENCE.md - Terminal manager
  - WT-DISPATCHER-REFERENCE.md - Worktree management
  - Plus main DISPATCHER-REFERENCE.md overview

- **Tutorial 11** - TM Dispatcher tutorial

### Changed

- **CLAUDE.md** - Updated Active Dispatchers to 8 (added wt)
- **Cross-references** - All dispatcher pages linked with "See also"
- **aiterm integration** - Added links to aiterm MCP and flow-cli docs

---

## [4.4.0] - 2025-12-30

### Added

- **tm dispatcher** - Terminal manager (aiterm integration)
  - `tm title <text>` - Set tab/window title (instant, shell-native)
  - `tm profile <name>` - Switch iTerm2 profile
  - `tm ghost` - Ghostty theme/font management
  - `tm switch` - Apply terminal context
  - `tm detect` - Detect project context
  - Aliases: `tmt`, `tmp`, `tmg`, `tms`, `tmd`

---

## [4.3.1] - 2025-12-30

### Fixed

- **wt status** - Fixed color rendering (use `%b` format for ANSI escape sequences)

---

## [4.3.0] - 2025-12-30

### Added

- **cc wt status** - Show worktrees with Claude session info
  - 🟢 Recent session (< 24h), 🟡 Old session, ⚪ No session
  - Shows branch name and last session timestamp

- **wt prune** - Comprehensive worktree cleanup
  - Prunes stale worktree references
  - Removes worktrees for merged feature branches
  - `--branches` flag to also delete the merged branches
  - `--force` to skip confirmation, `--dry-run` to preview

- **wt status** - Show worktree health and disk usage
  - Shows all worktrees with status (active/merged/stale)
  - Displays disk usage per worktree
  - Provides cleanup suggestions

- **g feature status** - Show merged vs active branches
  - Lists stale branches (merged to dev)
  - Lists active branches with commit count
  - Shows age of each branch

- **g feature prune --older-than** - Filter by branch age
  - `--older-than 30d` - Only branches older than 30 days
  - `--older-than 1w` - Only branches older than 1 week
  - `--older-than 2m` - Only branches older than 2 months

### Changed

- **g feature prune** - Now asks for confirmation before deleting
  - `--force` flag to skip confirmation (for scripting)
  - Safer default behavior

---

## [4.2.0] - 2025-12-29

### Added

- **Worktree + Claude Integration** - `cc wt` commands
  - `cc wt <branch>` - Launch Claude in worktree (creates if needed)
  - `cc wt pick` - fzf picker for existing worktrees
  - `cc wt yolo|plan|opus|haiku <branch>` - Mode chaining
  - Aliases: `ccw`, `ccwy`, `ccwp`
  - `_wt_get_path()` helper in wt-dispatcher

- **Branch Cleanup** - `g feature prune`
  - Delete merged feature branches safely
  - `--all` flag to also clean remote tracking branches
  - `-n` dry run to preview changes
  - Never deletes main, master, dev, develop, or current branch

### Fixed

- ZSH path array conflict in tests (renamed `local path` → `local result_path`)

---

## [4.1.0] - 2025-12-29

### Added

- **Git Feature Branch Workflow**
  - `g feature start <name>` - Create feature branch from dev
  - `g feature sync` - Rebase feature onto dev
  - `g feature list` - List feature/hotfix branches
  - `g feature finish` - Push and create PR to dev
  - `g promote` - Create PR: feature → dev
  - `g release` - Create PR: dev → main

- **Workflow Guard**
  - Blocks direct push to main/dev branches
  - Shows helpful message with correct workflow
  - Override: `GIT_WORKFLOW_SKIP=1 g push`

- **Git Worktree Dispatcher** - `wt`
  - `wt` - Navigate to worktrees folder
  - `wt list` - List all worktrees
  - `wt create <branch>` - Create worktree for branch
  - `wt move` - Move current branch to worktree
  - `wt remove <path>` - Remove a worktree
  - `wt clean` - Prune stale worktrees

### Changed

- Established feature → dev → main branching workflow

---

## [4.0.1] - 2025-12-27

### Added

- Code coverage documentation
- CI performance monitoring
- Phase 3 documentation (tutorials, FAQ)

### Fixed

- Minor documentation fixes

---

## [4.0.0] - 2025-12-27

### Added

- **Unified Sync Command** - `flow sync` orchestrates all data synchronization
  - Smart sync detection (shows what needs syncing)
  - Individual targets: `session`, `status`, `wins`, `goals`, `git`
  - Dry-run mode: `flow sync all --dry-run`
  - Scheduled sync via macOS launchd
  - Skip git option: `--skip-git` for quick local sync

- **Dopamine Features** - ADHD-friendly motivation system
  - Win tracking with `win "accomplishment"`
  - Auto-categorization: 💻 code, 📝 docs, 👀 review, 🚀 ship, 🔧 fix, 🧪 test
  - Streak tracking with visual indicators
  - Daily goals: `flow goal set 3`
  - Weekly summaries: `yay --week`

- **Extended .STATUS Format**
  - `wins:` - Win count for current day
  - `streak:` - Consecutive work days
  - `last_active:` - Last activity timestamp
  - `tags:` - Project tags for filtering

- **Dashboard Enhancements**
  - `Ctrl-E` - Edit .STATUS file
  - `Ctrl-S` - Quick status update
  - `Ctrl-W` - Log a win
  - Watch mode: `dash --watch`

### Changed

- Version bump from 3.6.x to 4.0.0 (major feature release)

---

## [3.6.3] - 2025-12-27

### Added

- Unit tests for `_flow_status_get_field` and `_flow_status_set_field`
- Release automation script (`scripts/release.sh`)
- Architecture roadmap and v4.0.0 planning docs

### Fixed

- Pure ZSH implementation in `win` command (removed bash dependencies)
- Static badge for private repository README

### Changed

- Improved code quality from review feedback

---

## [3.6.2] - 2025-12-27

### Fixed

- CC dispatcher now passes project args to `pick` instead of `claude`
- Pick variants work correctly with project names

### Changed

- Updated CC dispatcher reference documentation

---

## [3.6.1] - 2025-12-27

### Fixed

- Minor bug fixes and stability improvements

---

## [3.6.0] - 2025-12-26

### Added

- **CC Dispatcher** - Claude Code launcher with smart defaults
  - `cc` - Launch Claude in current directory
  - `cc pick` - Pick project, then launch Claude
  - `cc <project>` - Direct jump to project
  - `cc yolo` - Launch in YOLO mode (skip permissions)
  - `cc plan` - Launch in Plan mode
  - `cc opus` - Launch with Opus model
  - `cc resume` / `cc continue` - Resume sessions

### Changed

- CC dispatcher default changed to launch in current directory
- Updated documentation for CC dispatcher patterns

---

## [3.5.0] - 2025-12-26

### Added

- **Dopamine Features Documentation**
  - Comprehensive guide for win tracking
  - Streak system explained
  - Goal setting workflow

- **Navigation Improvements**
  - Updated mkdocs navigation
  - Exclude patterns for internal docs

### Changed

- Synced command reference with v3.5.0 features
- CI dependency updates (actions/checkout, actions/setup-python, actions/setup-node)

---

## [2.0.0] - 2025-12-25

### Added

- MIT License for plugin publishing
- Public repository setup

### Changed

- Major restructuring for open source release

---

## [2.0.0-beta.1] - 2025-12-24

### Added

- Week 2 CLI enhancements complete
- Phase P6 implementation

---

## [2.0.0-alpha.1] - 2025-12-22

### Added

- Phase P5D Phase 3 complete
- Version and release package system

---

## Version History Summary

| Version | Date       | Highlights                                        |
| ------- | ---------- | ------------------------------------------------- |
| 4.0.1   | 2025-12-27 | CI improvements, Phase 3 docs                     |
| 4.0.0   | 2025-12-27 | Sync command, dopamine features, extended .STATUS |
| 3.6.x   | 2025-12-26 | CC dispatcher, pure ZSH fixes                     |
| 3.5.0   | 2025-12-26 | Dopamine docs, CI updates                         |
| 2.0.0   | 2025-12-25 | Open source release                               |

---

## Upgrade Guides

### Upgrading to 4.0.0

No breaking changes. New features are additive:

```bash
# New sync command
flow sync          # Check what needs syncing
flow sync all      # Sync everything

# New dopamine features
win "Fixed bug"    # Log accomplishment
yay                # View recent wins
flow goal set 3    # Set daily goal

# Extended .STATUS (optional fields)
## wins: 5
## streak: 7
## last_active: 2025-12-27
```

### Upgrading to 3.6.0

New CC dispatcher available:

```bash
cc          # Launch Claude here
cc pick     # Pick project → Claude
cc yolo     # YOLO mode
```

---

## What's Next (v4.3.0+)

See [V4.3-ROADMAP.md](planning/V4.3-ROADMAP.md) for detailed implementation plans.

**Planned Features:**

- `cc wt status` - Show worktrees with Claude session info
- `cc wt clean` - Remove worktrees for merged branches
- `g feature prune --force` - Skip confirmation
- `g feature prune --older-than` - Filter by age
- `g feature status` - Show merged/unmerged branches
- `wt prune` - Combined cleanup (worktrees + branches)
- `wt status` - Show worktree health

**Future Considerations:**

- Remote state sync
- Multi-device support
- Shared templates

---

## Links

- **Documentation:** https://data-wise.github.io/flow-cli/
- **Repository:** https://github.com/Data-Wise/flow-cli
- **Issues:** https://github.com/Data-Wise/flow-cli/issues
- **Roadmap:** [V4.3-ROADMAP.md](planning/V4.3-ROADMAP.md)
