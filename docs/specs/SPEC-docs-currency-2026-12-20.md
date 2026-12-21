# SPEC: Docs currency pass for the unreleased `dev` work

| | |
|---|---|
| **Status** | Draft v4 (teaching docs dropped 2026-12-20; v3 was revised after two Codex `sol` reviews) |
| **Created** | 2026-12-20 |
| **Author** | dt + Claude |
| **Target** | `dev`, Markdown only. This work does not publish the site or cut a release. |
| **Effort** | ~1h |

---

## Overview

The live site is v7.17.3: docs deploy from `main` and the last docs deploy succeeded on
2026-09-09. `dev` holds 31 commits that are not on `main` (confirm the base before editing).
They include user-facing work in no release tag: `teach check` (#359, #519), `teach dashboard`
(#275, #522), the `claude-sync` fixes (#529-#531), `--help` guards for `focus`/`catch`/`crumb`/`win`
(#524, #525), test-runner changes (#526, #527, #534, #536), the Docker completions fix (#535), and
the Claude alias and `R`/radian config changes (#533, #538, #539).
Two documentation gaps follow (the unreleased changelog and the conflicting test counts); teaching docs are out of scope by decision. This spec fixes them without a release; release-facing copy and
version labels are reserved for the release PR.

## Evidence (probed 2026-12-20, read-only)

- No tag contains `lib/dispatchers/teach-dashboard.zsh` or `teach-check.zsh`.
- Both changelogs have an empty `## [Unreleased]`. `tests/test-changelog-parity.zsh` compares only the text between `## [Unreleased]` and the next version heading (it extracts with `awk`, so the heading itself is not compared); historical drift is reported but does not fail.
- `docs/guides/TESTING.md` gives conflicting suite counts: line 27 "85 total — 84 passed", line 267 "67 suites ... 66 passed", line 411 "179 files ... 84 of 85".
- `mkdocs build --strict` passes (5.8 s, no warnings); `scripts/lint-docs.sh` reports the known advisory backlog (~394 errors; 101 in `QUARTO-WORKFLOW-PHASE-2-GUIDE.md`).
- `scripts/check-doc-updates.sh --since 00f449c49` flags 16 new functions, six dispatchers (`teach-check`, `teach-dashboard`, `teach`, `teach-help`, `teach-main`, `teach-status`) and three commands (`adhd`, `capture`, `status`). Its matching rules are heuristic, so it is a review aid and not a gate.
- `capture.md:190` and `status.md:298` already document `--help`; #524/#525 made the commands behave as documented. There is no `adhd.md` page.
- radian is still referenced in `r-dispatcher.zsh` (`command -v radian`, line 15), `doctor.zsh` and `setup.zsh`; #533 changed the shipped zshrc. Runtime compatibility is not retested here.

## Changes

### C1. `[Unreleased]` in both changelogs (identical text)

In each of `CHANGELOG.md` and `docs/CHANGELOG.md`, replace the span from the existing `## [Unreleased]` heading up to, but not including, the `## [7.17.3]` heading with the block below, followed by one blank line:

```markdown
## [Unreleased]

### Fixed

- `focus`/`catch`/`crumb`/`win --help` no longer written as data (#524, #525)
- `claude-sync` commits what it adds and skips only `flow-test-sandbox` memory directories (#529-#531)
- Test runner prints the last 40 lines of a failing suite, and `stat` flavor detection works with uutils on Ubuntu CI (#534, #536)
- Test suites that write via `$PWD` run in a sandboxed working directory (#526, #527)
- Docker completions `fpath` is set before `compinit` (#535)

### Changed

- Claude aliases point at `~/.claude-personal`; `claude-work`/`cc-work` remain as deprecated forwards; `claude-use` picks the account for Codex-delegated jobs (#538, #539)
- `R` is aliased to `arf` and the radian config was dropped from the shipped `zshrc` (#533)
```

Details marked "40 lines", "Ubuntu CI" and "deprecated forwards" come from the commit bodies, not the subjects. Selection rule: entries cover user-visible behavior; internal housekeeping (#523 dead loader cleanup, #528 radian version-cache hardening, the opencode PATH line) is intentionally omitted.

### C2. `docs/guides/TESTING.md` — remove the conflicting counts

- Replace the three rows at lines 26-28 (`Test files`, `Test suites (run-all.sh)`, `Test functions`) with:
  `| Test suites | Registered in `tests/run-all.sh`; expected 0 failed, 0 timeout |`
- Replace the `Expected skips` row (line 29) with:
  `| Expected skips | `e2e-em-dispatcher` skips when no IMAP account is configured; other skips depend on available prerequisites |`
- Replace lines 267-269 with:
  `` `run-all.sh` exits **0** when there are no failures or timeouts. `e2e-em-dispatcher` skips when no IMAP account is configured. ``
- Delete line 411 (`**Test Count:** ...`).
- Rename `### Test Statistics` to `### Test suite expectations` and the table header `| Metric | Count |` to `| Metric | Expectation |`.
- In the `CI` row (line 30) remove the transient `(green on the Ubuntu runner)`.

## Non-goals

- No release, version bump or `mkdocs gh-deploy` (CI deploys on push to `main`).
- `README.md` and `docs/index.md` "What's New" (still v7.17.2) are synced by hand in the release PR; they describe shipped releases.
- Teaching docs are excluded (decided 2026-12-20): no `teach` rows in `docs/commands/teach.md`, no `teach check`/`teach dashboard` sections in the dispatcher guide, and no teach entries in the changelog, because the teaching part of flow-cli is planned to be removed later. The code still ships `teach check` and `teach dashboard`, so they stay undocumented and absent from the release notes until that removal is decided.
- No code changes. The radian docs match the shipped code and are left alone.
- The markdown-lint backlog stays advisory and untouched.
- Runner-debugging and CI-phasing text elsewhere in `TESTING.md` is not reviewed here; track it as a follow-up.

## Acceptance

1. `FLOW_DEBUG=0 zsh tests/test-changelog-parity.zsh` passes (bare `zsh` fails with `FLOW_DEBUG: parameter not set`; `run-all.sh` sets it), and in each changelog `grep -c '^## \[Unreleased\]'` prints 1, the body equals the C1 block, and the diff ends before `## [7.17.3]`. (The parity test alone also passes when both headings are missing or both bodies are identically wrong.)
2. `mkdocs build --strict -d <scratch dir> > <scratch dir>.log 2>&1` exits 0 and the log has no warnings.
3. `npx --no-install prettier --check <changed paths>` passes; run it on the same paths before the edits so a baseline failure is not blamed on them.
4. Content checks: the `TESTING.md` replacements, deletions, rename and `CI` row match C4. `grep -nE '\b(85|84|67|66|179)\b' docs/guides/TESTING.md` is reviewed hit by hit (exit 1 = no match, exit 2 = error).
5. Scope: record `git status --porcelain` and the starting commit first; afterwards `git diff --stat <starting commit>` and `git status --porcelain` show only `CHANGELOG.md`, `docs/CHANGELOG.md`, `docs/guides/TESTING.md`, and this spec (`SPEC-docs-currency-2026-12-20.md`); no non-`.md` file; read the full diff of each allowed file.
6. `scripts/lint-docs.sh` diagnostics for the changed files are compared before and after by file, rule and affected text, allowing for shifted line numbers; no newly introduced diagnostic.
7. Re-run `bash scripts/check-doc-updates.sh --since 00f449c49` and record a disposition, with a supporting reference, for each warning (or each explicitly listed set that shares a rationale) in the PR description. It is a review aid, not a pass/fail gate.

## Considered and declined

- Teaching docs (the former C2 `teach.md` rows and C3 dispatcher-guide sections) and the three teach changelog bullets: dropped 2026-12-20 because the teaching part of flow-cli is planned to be removed later. A review suggestion for an "available on dev" note under the `teach.md` table was moot for the same reason.

## Open questions

1. TESTING.md: counts removed (decided). Refresh would drift every release.
2. Whether the release PR should add a "What's New" step to `scripts/release.sh` so README and `docs/index.md` stop drifting.
