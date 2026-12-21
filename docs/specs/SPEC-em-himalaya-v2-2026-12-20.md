# SPEC: Make `em` work on himalaya v2

**Status:** decided, 2026-12-20 | **Issue:** #542 | **Target:** v7.18.x

## Problem

`lib/em-himalaya.zsh` was written for himalaya v1. On himalaya v2.2.1 and v3.0.0 (the current Homebrew stable; both checked) most calls fail with
`unrecognized subcommand` or `unexpected argument`. Issue #542 first listed four `folder` calls;
checking every call against `himalaya <subcommand> --help` shows the whole wrapper layer is affected.
CI never notices: it has no himalaya, so the e2e suite skips, and `test-em-v2-folders.zsh` mocks the
wrappers.

## Inventory (v2.2.1, verified with `--help`, 2026-12-20)

### Subcommands that no longer exist

| v1 call | v2 replacement | Notes |
|---|---|---|
| `folder list` | `mailbox list` | `--counts` is new |
| `folder create/delete/expunge <name>` | `imap create/delete/expunge <MAILBOX>` | IMAP-only; other backends need their own command or a clear "unsupported" message |
| `message export [--full] -f F -d DIR ID` | none found | needs an alternative: `message read --raw`, or `attachment download` |
| `message watch --folder F`, `envelope watch --folder F` | none found | missing on v2.2.1 and v3.0.0 |
| `template reply/write/forward/send` | none | v2 has no `template`; composing goes through `message compose/reply/forward` |
| `message write` | `message compose` | flag-based (`--to`, `--subject`, `--body`, `--body-file`, `--attach`, `--save`, `--send`) |

### Flag and output changes on commands that still exist

| Area | v1 form used by em | v2 form |
|---|---|---|
| Folder selection | `-f, --folder F` | `-m, --mailbox NAME` (`message move` keeps `-f/--from` and takes `--to`) |
| JSON output | `--output json` | `--json` |
| `flag add/remove` | `flag add ID FLAG` | `flag add --flag FLAG [IDS]...` |
| `message read` | `-f F ID` | `-m F ID`, plus `--raw`, `--seen` |
| `attachment list/download` | no folder flag | `-m` available; `download` takes `[ATTACHMENT-ID]...` |

Unchanged in shape: `envelope list --page-size`, `message delete` (folder flag renamed),
`attachment download --dir`.

## Decisions (2026-12-20)

1. **Versions: v2/v3 only.** The v2.2.1 and v3.0.0 CLIs match for everything `em` uses. `em` stops
   supporting v1; `flow doctor` flags v1 and prints an upgrade message, and a v1 install gets that
   message from `em` instead of raw subcommand errors.
2. **Backends: IMAP only for folder management.** `em create-folder`, `delete-folder` and expunge use
   `himalaya imap create|delete|expunge`. On an account without an IMAP backend they print
   "not supported on this backend" and exit non-zero. Listing uses the shared `mailbox list`.
3. **Gaps are disabled, not rebuilt.** `message export` (used by `em html` and export-based reading),
   `message watch` and `envelope watch` have no v2/v3 command. They print
   "not available on himalaya v2/v3" and exit non-zero. Rebuilding them is optional and on demand.
   `template *` is a rewrite onto `message compose/reply/forward`, not a loss.

## Design

1. **One layer.** Thin wrappers (`_em_hml_envelopes`, `_em_hml_read`, `_em_hml_flag`,
   `_em_hml_mailboxes`, ...) own every himalaya spelling. Callers in `em-himalaya.zsh` and the
   dispatcher never spell a himalaya subcommand directly.
2. **Version gate once.** A single check (reusing `_em_hml_version`) rejects himalaya below 2 with the
   upgrade message, so no wrapper needs a v1 branch.
3. **No silent failure.** Remove `2>/dev/null` where it hides a missing subcommand, and map
   "unsupported" to an explicit message and a non-zero exit.

## Test strategy

- A stub `himalaya` on `PATH` whose command tree matches the v2/v3 subcommand list exactly (from a
  checked-in fixture of the `--help` command tree). Any wrapper that calls a subcommand or flag
  outside the fixture fails the suite.
- Keep the existing mocked tests, but fail the suite when a mock covers a command the fixture lacks.
- The e2e suite keeps running against a real install locally. It must fail on a v1-only call
  instead of passing on error text.

## Slices (one PR each)

1. **Wrapper layer, version gate and folders:** command-tree fixture and stub, v1 rejection with the
   upgrade message and the `flow doctor` check, `em folders` via `mailbox list`,
   create/delete/expunge via `imap`.
2. **Read path:** `envelope list`, `message read`, `--json`, `-f` to `-m`, `flag`, `attachment`.
3. **Write path:** `message compose/reply/forward` replacing `write` and `template *`.
4. **Disabled features:** export and both watch commands print the "not available" message. Optional
   rebuild only if requested.

## Open questions

None blocking. Whether to rebuild export and watch is deferred until someone misses them.

## Out of scope

The atlas `[DEBUG scan]` noise (atlas #122) and the shell-state test fixes (#541).
