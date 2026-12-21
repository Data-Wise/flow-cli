# GRILL: Open items after the 2026-12-20 prompt audit and docs review

| | |
|---|---|
| **Date** | 2026-12-20 |
| **Target** | Open items: docs spec C1-C4, "What's New" drift, cc-config rule issues, unversioned/dirty files, v7.18.0 timing |
| **Related** | `SPEC-docs-currency-2026-12-20.md` (v4); cc-config issues #218, #221-#224 |
| **Revised** | After a Codex `sol` adversarial review of this ledger (decisions 1, 3, 4, 5, 6 and the order tightened) |

## Decisions

1. **Release timing — docs spec first, then release v7.18.0.** Evidence: last release 102 days ago (2026-09-09); dev CI green; `main` requires "ZSH Plugin Tests"; `SPEC-teach-check-2026-09-09.md` targets v7.18.0 (confirm against the tags at release time). Consequence accepted: the release is prepared from a clean checkout, because `release.sh` has no clean-tree guard and only edits version strings (commit, tag and push are manual steps it prints).
2. **"What's New" drift — release-time guard.** `release.sh` (or a test) fails when the version in the README and `docs/index.md` "What's New" blocks differs from the release version; the highlights stay hand-written. The guard must land on `dev`, tested, before the release is prepared: tests for a version mismatch, a missing block, a duplicate block, and a correct candidate.
3. **Force-push of feature branches (cc-config #218 item 2) — lease-force own branches, with guards.** A session may run `git push --force-with-lease` on a `feature/*` branch it created, after announcing it, only when no other PR depends on the branch; it first records the observed remote tip in a recoverable ref and uses that tip as the expected lease value. It asks for any other branch; `main` is never force-pushed; `dev`/`draft` stay confirm-first. Consequence accepted: standing authority to rewrite a remote branch; recovery is through the recorded tip. To apply: reword the force-push line in cc-config `home/CLAUDE.md`; #218 item 1 is already fixed, so close #218 once item 2 lands.
4. **`dev-tools/CLAUDE.md` history — track with chezmoi (cc-config #224).** Superseded the first ruling ("leave unversioned"). The `dotfiles` source repo is private. Before applying, review the source/target diff; import local changes only after reviewing them and confirming the file is a regular managed file (no `re-add` of templates). Open: whether the five other root docs join it.
5. **`.claude/settings.local.json` — untrack and gitignore, in its own PR.** `git rm --cached` plus a `.gitignore` entry, via a feature branch (non-`.md`, so not directly on `dev`), independent of the release guard. Before the deletion lands, copy the local file aside in every checkout that tracks it (flow-cli has a worktree, `feature-claude-personal-aliases`), then restore it after updating and verify `git ls-files` omits it and `git check-ignore` matches. History keeps old versions. `zsh/.zsh_plugins.zsh` (antidote-generated, tracked) is left as is.
6. **cc-config #221-#223 triage — resolve #223 now; defer #221 and #222.** #223 is mechanical drift (counts, scope notes, stale dates, the `git branch -a | grep` check, the Read-token figure); check each correction against its current source before editing. #221 (cross-repo read scope, PR-watch authorization) and #222 (failing E2E on both branches) stay open; if an operation raises either question, pause that operation and settle the boundary first.

7. **Teaching part — to be removed later; drop the teaching docs from the spec now.** The user decided on 2026-12-20 that the teaching part of flow-cli will be removed later, so the spec no longer adds `teach` rows, dispatcher-guide sections or changelog entries (the former C2, C3 and three changelog bullets). Consequence accepted: the code still ships `teach check` and `teach dashboard` (and the `teach week` fix), so the v7.18.0 notes and docs omit them until the removal is decided; if the removal is dropped, add that documentation back.

## Implementation order (handoff)

1. Apply spec C1-C2 (the unreleased changelog and the `TESTING.md` counts) on `dev` (docs only, `.md`): `SPEC-docs-currency-2026-12-20.md` v4 and its acceptance checks.
2. Add the "What's New" guard to `release.sh` with tests (decision 2); land it on `dev`.
3. Independent of the release, in any order: cc-config #223, the force-push line and #218, and #224 (decision 4); the `settings.local.json` untracking PR (decision 5).
4. Release v7.18.0 from a clean checkout; preserve the unrelated local edits in their original checkout. In the release changes: bump versions with `release.sh`; promote the shared `[Unreleased]` entries into a `[7.18.0]` section in both changelogs; update both "What's New" blocks; run the guard; open the dev to main PR; verify the PR head and the required check before merge; then verify the tag, the GitHub release and the live docs version. Record how a failed preparation or deploy is recovered.

## Open Questions

- cc-config #221 and #222 deferred (decision 6).
- Whether `zsh/.zsh_plugins.zsh` should also be untracked; it may be deployed from the repo.
- Whether the five other root docs in `dev-tools/` join `CLAUDE.md` under chezmoi (#224).
- Release readiness is not certified here: current tags, branch protection and the full `release.sh` side effects are to be confirmed at release time.
