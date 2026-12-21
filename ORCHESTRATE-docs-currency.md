# ORCHESTRATE: docs-currency (C1 changelog, C2 TESTING.md)

|            |                                                                                                                           |
| ---------- | ------------------------------------------------------------------------------------------------------------------------- |
| **Branch** | `feature/docs-currency` (worktree `~/.git-worktrees/flow-cli/docs-currency`)                                              |
| **Base**   | `origin/dev` at `0b4e188cf`                                                                                               |
| **Spec**   | `docs/specs/SPEC-docs-currency-2026-12-20.md` (v4); decisions in `docs/specs/GRILL-open-items-2026-12-20.md`              |
| **Goal**   | Docs only: fill the unreleased changelog and remove the conflicting test counts. Teaching docs are excluded (decision 7). |

## Why a worktree

The main checkout (`~/projects/dev-tools/flow-cli`) holds two unrelated dirty files, `.claude/settings.local.json` and `zsh/.zsh_plugins.zsh`. They must never reach a commit. This worktree starts from committed `dev`, so they are absent. Do not touch the main checkout; do not run `git add -A` or `git add -u`; stage by explicit path.

## Starting state

- C1 is **pre-applied and uncommitted** in `CHANGELOG.md` and `docs/CHANGELOG.md` (patch also at `/private/tmp/claude-501/s/607947810887/scratchpad/build/c1.patch`, if the scratchpad still exists). In the earlier session it passed: parity 3/3, `mkdocs build --strict` exit 0 with no warnings, prettier clean, lint 0 diagnostics, scope limited to the two files.
- Prettier rewrote only the root changelog (blank line after each `###` heading), so the two bodies had to be aligned. The final body in both files has blank lines after the headings; the spec's C1 block does not yet show them.

## Tasks

1. **Verify C1.** `FLOW_DEBUG=0 zsh tests/test-changelog-parity.zsh` (bare `zsh` fails with `FLOW_DEBUG: parameter not set`; `run-all.sh` sets it). Each changelog has exactly one `## [Unreleased]` heading and the diff ends before `## [7.17.3]`. Commit: `docs(changelog): record unreleased dev changes` (stage the two files by path).
2. **Do C2** per the spec's section C2 (`docs/guides/TESTING.md`): replace the three count rows with one `| Test suites | ... |` row, replace the `Expected skips` row, replace lines 267-269, delete line 411, rename `### Test Statistics` to `### Test suite expectations` with header `| Metric | Expectation |`, and drop `(green on the Ubuntu runner)` from the `CI` row. Line numbers refer to the file on `dev`; re-read before editing. Commit: `docs(testing): drop the conflicting suite counts`.
3. **Fix the spec** in one more commit: add the blank lines after the `###` headings in the C1 block, note `FLOW_DEBUG=0` in acceptance 1, and refresh the status line.
4. **Acceptance** (spec section Acceptance): parity plus the independent heading and body checks; `mkdocs build --strict -d <scratch dir>` exit 0, no warnings; `npx --no-install prettier --check` on the changed paths; the `TESTING.md` content checks and a hit-by-hit review of `grep -nE '\b(85|84|67|66|179)\b' docs/guides/TESTING.md`; `git diff --stat origin/dev` shows only the allowed files; `scripts/lint-docs.sh` diagnostics for the changed files unchanged; `bash scripts/check-doc-updates.sh --since 00f449c49` with a disposition per warning group in the PR description.

## Rules

- Stage by explicit path only. `git status` must be clean before each commit apart from the intended files.
- Conventional commits, with the attribution line from the session reminder.
- Push the branch after the first commit (`git push -u origin feature/docs-currency`); a branch that exists only locally is lost when its worktree is removed.

## Delivery

1. Open a PR `feature/docs-currency` to `dev` with the acceptance results and warning dispositions in the body.
2. Watch CI; ask before merging (squash).
3. Delete this `ORCHESTRATE-docs-currency.md` from the branch before the merge.
4. After the merge: `git worktree remove ~/.git-worktrees/flow-cli/docs-currency` in its own Bash call, with no force flag. The repo auto-deletes the merged branch.

## Done when

The PR is merged to `dev`, the main checkout still shows only the two unrelated dirty files with their SHA-256 prefixes unchanged (`21f8fafdb09d0e79` for `settings.local.json`, `00a424647799cda4` for `zsh/.zsh_plugins.zsh`), and the worktree is gone.

## Tooling note (worktree)

This worktree has no `node_modules` and no generated `.husky/_` folder, so `npx --no-install prettier` fails and the pre-commit hook (lint-staged) does **not** run on commits made here. Run formatting by hand with the main checkout's binary, read-only: `/Users/davood/projects/dev-tools/flow-cli/node_modules/.bin/prettier --check <paths>` (use `--write` on files you edited), and re-stage before committing. Alternatively run `npm ci` in the worktree.
